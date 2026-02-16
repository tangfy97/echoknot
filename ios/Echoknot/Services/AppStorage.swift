import Foundation

protocol AppStateStore: Sendable {
    func loadAppState() async -> PersistedState
    func saveAppState(_ state: PersistedState, sequence: UInt64) async
}

actor AppStorage: AppStateStore {
    static let shared = AppStorage()

    private enum StorageSource {
        case primaryFile
        case backupFile
        case defaults
        case legacyDefaults
        case none
    }

    private struct PersistedEnvelope: Codable {
        let schemaVersion: Int
        let savedAtMs: Int64
        let state: PersistedState
    }

    private let schemaVersion = 2
    private let storageFolderName = "echoknot"
    private let primaryFileName = "state.json"
    private let backupFileName = "state.backup.json"
    private let defaultsKey = "echoknot_state_v2"
    private let legacyDefaultsKey = "echoknot_state"
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private var latestSavedSequence: UInt64 = 0

    private var storageFolderURL: URL? {
        do {
            let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            let folder = base.appendingPathComponent(storageFolderName, isDirectory: true)
            if !FileManager.default.fileExists(atPath: folder.path) {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            }
            try? FileManager.default.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: folder.path
            )
            return folder
        } catch {
            return nil
        }
    }

    private var primaryFileURL: URL? {
        storageFolderURL?.appendingPathComponent(primaryFileName)
    }

    private var backupFileURL: URL? {
        storageFolderURL?.appendingPathComponent(backupFileName)
    }

    func loadAppState() async -> PersistedState {
        let (state, source) = loadBestAvailableState()
        let normalized = normalize(state)
        healStorageIfNeeded(with: normalized, loadedFrom: source)
        return normalized
    }

    func saveAppState(_ state: PersistedState, sequence: UInt64) async {
        guard sequence >= latestSavedSequence else { return }
        latestSavedSequence = sequence

        let snapshot = normalize(state)
        backupPrimarySnapshotIfPossible()

        let wrotePrimary = writeToFile(snapshot, at: primaryFileURL)
        if !wrotePrimary {
            _ = writeToFile(snapshot, at: backupFileURL)
        }
        writeToDefaults(snapshot)
    }

    private func loadBestAvailableState() -> (PersistedState, StorageSource) {
        if let state = readFromFile(primaryFileURL) {
            return (state, .primaryFile)
        }

        if let state = readFromFile(backupFileURL) {
            return (state, .backupFile)
        }

        if let state = readFromDefaults(key: defaultsKey) {
            return (state, .defaults)
        }

        if let state = readFromDefaults(key: legacyDefaultsKey) {
            return (state, .legacyDefaults)
        }

        return (.default, .none)
    }

    private func healStorageIfNeeded(with state: PersistedState, loadedFrom source: StorageSource) {
        switch source {
        case .primaryFile:
            writeToDefaults(state)
        case .backupFile, .defaults, .legacyDefaults:
            _ = writeToFile(state, at: primaryFileURL)
            _ = writeToFile(state, at: backupFileURL)
            writeToDefaults(state)
        case .none:
            break
        }
    }

    private func readFromFile(_ url: URL?) -> PersistedState? {
        guard let url else { return nil }
        do {
            let data = try Data(contentsOf: url)
            return decodeState(from: data)
        } catch {
            return nil
        }
    }

    @discardableResult
    private func writeToFile(_ state: PersistedState, at url: URL?) -> Bool {
        guard let url else { return false }
        do {
            let data = try encodeEnvelope(for: state)
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            return true
        } catch {
            return false
        }
    }

    private func backupPrimarySnapshotIfPossible() {
        guard let primaryFileURL, let backupFileURL else { return }
        guard FileManager.default.fileExists(atPath: primaryFileURL.path) else { return }

        do {
            if FileManager.default.fileExists(atPath: backupFileURL.path) {
                try FileManager.default.removeItem(at: backupFileURL)
            }
            try FileManager.default.copyItem(at: primaryFileURL, to: backupFileURL)
        } catch {
            // Best-effort backup copy. Primary save and defaults fallback still proceed.
        }
    }

    private func readFromDefaults(key: String) -> PersistedState? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return decodeState(from: data)
    }

    private func writeToDefaults(_ state: PersistedState) {
        guard let envelopeData = try? encodeEnvelope(for: state) else { return }
        UserDefaults.standard.set(envelopeData, forKey: defaultsKey)

        // Keep legacy shape for one-version rollback compatibility.
        if let legacyData = try? encoder.encode(state) {
            UserDefaults.standard.set(legacyData, forKey: legacyDefaultsKey)
        }
    }

    private func decodeState(from data: Data) -> PersistedState? {
        if let envelope = try? decoder.decode(PersistedEnvelope.self, from: data) {
            return envelope.state
        }
        return try? decoder.decode(PersistedState.self, from: data)
    }

    private func encodeEnvelope(for state: PersistedState) throws -> Data {
        let envelope = PersistedEnvelope(
            schemaVersion: schemaVersion,
            savedAtMs: Int64(Date().timeIntervalSince1970 * 1000),
            state: state
        )
        return try encoder.encode(envelope)
    }

    private func normalize(_ state: PersistedState?) -> PersistedState {
        guard let state else { return .default }

        let language = UIHelpers.learningLanguageOptions.contains(state.settings.targetLanguage)
            ? state.settings.targetLanguage
            : AppSettings.default.targetLanguage

        return PersistedState(
            vocab: state.vocab,
            settings: AppSettings(
                targetLanguage: language,
                aiQuotaExceeded: state.settings.aiQuotaExceeded,
                showRecentPreview: state.settings.showRecentPreview,
                onboardingSeen: state.settings.onboardingSeen,
                showStoryCard: state.settings.showStoryCard,
                reliabilityNotesSeen: state.settings.reliabilityNotesSeen,
                appLanguage: state.settings.appLanguage
            )
        )
    }
}
