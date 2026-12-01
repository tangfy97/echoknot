import CryptoKit
import Foundation
import Security

protocol AppStateCryptor: Sendable {
    func encrypt(_ plaintext: Data) throws -> Data
    func decrypt(_ payload: Data) throws -> Data
}

enum AppStateCryptoError: Error {
    case invalidPayload
    case keyUnavailable
}

protocol AppStateKeyProvider: Sendable {
    var keyIdentifier: String { get }
    func symmetricKey() throws -> SymmetricKey
}

struct LocalDeviceStateKeyProvider: AppStateKeyProvider {
    static let shared = LocalDeviceStateKeyProvider()

    private static let service = "com.tangspark.echoknot.state-key"
    private static let account = "local-device-v1"
    private static let keyLength = 32

    let keyIdentifier = "local-device-v1"

    func symmetricKey() throws -> SymmetricKey {
        if let existing = try readKeyData() {
            return SymmetricKey(data: existing)
        }

        let generated = try generateKeyData()
        try writeKeyData(generated)
        return SymmetricKey(data: generated)
    }

    private func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: Self.account
        ]
    }

    private func readKeyData() throws -> Data? {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        switch status {
        case errSecSuccess:
            return item as? Data
        case errSecItemNotFound:
            return nil
        default:
            throw AppStateCryptoError.keyUnavailable
        }
    }

    private func writeKeyData(_ keyData: Data) throws {
        var addQuery = baseQuery()
        addQuery[kSecValueData as String] = keyData
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        if addStatus == errSecSuccess {
            return
        }

        guard addStatus == errSecDuplicateItem else {
            throw AppStateCryptoError.keyUnavailable
        }

        let updateStatus = SecItemUpdate(
            baseQuery() as CFDictionary,
            [
                kSecValueData as String: keyData,
                kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            ] as CFDictionary
        )

        guard updateStatus == errSecSuccess else {
            throw AppStateCryptoError.keyUnavailable
        }
    }

    private func generateKeyData() throws -> Data {
        var data = Data(count: Self.keyLength)
        let status = data.withUnsafeMutableBytes { bytes in
            guard let baseAddress = bytes.baseAddress else { return errSecParam }
            return SecRandomCopyBytes(kSecRandomDefault, Self.keyLength, baseAddress)
        }
        guard status == errSecSuccess else {
            throw AppStateCryptoError.keyUnavailable
        }
        return data
    }
}

struct AESGCMAppStateCryptor: AppStateCryptor {
    private struct EncryptedPayload: Codable {
        let storageFormat: String
        let algorithm: String
        let keyID: String
        let sealedBoxBase64: String
    }

    private static let storageFormat = "echoknot.encrypted.v1"
    private static let algorithm = "AES.GCM.256"

    static let localDefault = AESGCMAppStateCryptor(keyProvider: LocalDeviceStateKeyProvider.shared)

    private let keyProvider: any AppStateKeyProvider
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(keyProvider: any AppStateKeyProvider) {
        self.keyProvider = keyProvider
    }

    func encrypt(_ plaintext: Data) throws -> Data {
        let key = try keyProvider.symmetricKey()
        let sealedBox = try AES.GCM.seal(plaintext, using: key)

        guard let combined = sealedBox.combined else {
            throw AppStateCryptoError.keyUnavailable
        }

        let payload = EncryptedPayload(
            storageFormat: Self.storageFormat,
            algorithm: Self.algorithm,
            keyID: keyProvider.keyIdentifier,
            sealedBoxBase64: combined.base64EncodedString()
        )
        return try encoder.encode(payload)
    }

    func decrypt(_ payload: Data) throws -> Data {
        let encrypted = try decoder.decode(EncryptedPayload.self, from: payload)
        guard encrypted.storageFormat == Self.storageFormat,
              encrypted.algorithm == Self.algorithm,
              encrypted.keyID == keyProvider.keyIdentifier,
              let combined = Data(base64Encoded: encrypted.sealedBoxBase64),
              let sealedBox = try? AES.GCM.SealedBox(combined: combined) else {
            throw AppStateCryptoError.invalidPayload
        }

        let key = try keyProvider.symmetricKey()
        return try AES.GCM.open(sealedBox, using: key)
    }
}
