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

    static let schemaVersion = 2
    static let storageFolderName = "echoknot"
    static let primaryFileName = "state.json"
    static let backupFileName = "state.backup.json"
    static let defaultsKey = "echoknot_state_v2"
    static let legacyDefaultsKey = "echoknot_state"

    private let fileManager: FileManager
    private let userDefaults: UserDefaults
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let cryptor: any AppStateCryptor
    private let primaryFileURL: URL?
    private let backupFileURL: URL?

    private var latestSavedSequence: UInt64 = 0

    init(
        fileManager: FileManager = .default,
        userDefaults: UserDefaults = .standard,
        baseDirectoryURL: URL? = nil,
        cryptor: any AppStateCryptor = AESGCMAppStateCryptor.localDefault
    ) {
        self.fileManager = fileManager
        self.userDefaults = userDefaults
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
        self.cryptor = cryptor

        let urls = Self.resolveStorageURLs(
            fileManager: fileManager,
            baseDirectoryURL: baseDirectoryURL
        )
        self.primaryFileURL = urls.primary
        self.backupFileURL = urls.backup
    }

    nonisolated static func warmStartState(
        userDefaults: UserDefaults = .standard,
        cryptor: any AppStateCryptor = AESGCMAppStateCryptor.localDefault
    ) -> PersistedState? {
        let decoder = JSONDecoder()

        if let data = userDefaults.data(forKey: defaultsKey),
           let state = decodeStateFromStoredData(from: data, decoder: decoder, cryptor: cryptor) {
            return state
        }

        if let data = userDefaults.data(forKey: legacyDefaultsKey),
           let state = decodeStateFromStoredData(from: data, decoder: decoder, cryptor: cryptor) {
            return state
        }

        return nil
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

    private static func resolveStorageURLs(
        fileManager: FileManager,
        baseDirectoryURL: URL?
    ) -> (primary: URL?, backup: URL?) {
        let resolvedBase = baseDirectoryURL ?? (try? fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ))

        guard let resolvedBase else {
            return (nil, nil)
        }

        let folder = resolvedBase.appendingPathComponent(storageFolderName, isDirectory: true)
        do {
            if !fileManager.fileExists(atPath: folder.path) {
                try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
            }
            try? fileManager.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: folder.path
            )

            let primary = folder.appendingPathComponent(primaryFileName)
            let backup = folder.appendingPathComponent(backupFileName)
            return (primary, backup)
        } catch {
            return (nil, nil)
        }
    }

    private func loadBestAvailableState() -> (PersistedState, StorageSource) {
        if let state = readFromFile(primaryFileURL) {
            return (state, .primaryFile)
        }

        if let state = readFromFile(backupFileURL) {
            return (state, .backupFile)
        }

        if let state = readFromDefaults(key: Self.defaultsKey) {
            return (state, .defaults)
        }

        if let state = readFromDefaults(key: Self.legacyDefaultsKey) {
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
        guard fileManager.fileExists(atPath: primaryFileURL.path) else { return }

        do {
            if fileManager.fileExists(atPath: backupFileURL.path) {
                try fileManager.removeItem(at: backupFileURL)
            }
            try fileManager.copyItem(at: primaryFileURL, to: backupFileURL)
        } catch {
            // Best-effort backup copy. Primary save and defaults fallback still proceed.
        }
    }

    private func readFromDefaults(key: String) -> PersistedState? {
        guard let data = userDefaults.data(forKey: key) else { return nil }
        return decodeState(from: data)
    }

    private func writeToDefaults(_ state: PersistedState) {
        guard let envelopeData = try? encodeEnvelope(for: state) else { return }
        userDefaults.set(envelopeData, forKey: Self.defaultsKey)
        // Remove older plaintext snapshot key once encrypted storage is available.
        userDefaults.removeObject(forKey: Self.legacyDefaultsKey)
    }

    private func decodeState(from data: Data) -> PersistedState? {
        Self.decodeStateFromStoredData(from: data, decoder: decoder, cryptor: cryptor)
    }

    private nonisolated static func decodeStateFromStoredData(
        from data: Data,
        decoder: JSONDecoder,
        cryptor: any AppStateCryptor
    ) -> PersistedState? {
        // New format: encrypted payload; fallback keeps backward compatibility with plain snapshots.
        if let decrypted = try? cryptor.decrypt(data),
           let state = decodePersistedState(from: decrypted, decoder: decoder) {
            return state
        }
        return decodePersistedState(from: data, decoder: decoder)
    }

    private nonisolated static func decodePersistedState(from data: Data, decoder: JSONDecoder) -> PersistedState? {
        if let envelope = try? decoder.decode(PersistedEnvelope.self, from: data) {
            return envelope.state
        }
        return try? decoder.decode(PersistedState.self, from: data)
    }

    private func encodeEnvelope(for state: PersistedState) throws -> Data {
        let envelope = PersistedEnvelope(
            schemaVersion: Self.schemaVersion,
            savedAtMs: Int64(Date().timeIntervalSince1970 * 1000),
            state: state
        )
        let plain = try encoder.encode(envelope)
        do {
            return try cryptor.encrypt(plain)
        } catch {
            // Keep persistence reliable even if Keychain is temporarily unavailable.
            return plain
        }
    }

    private func normalize(_ state: PersistedState?) -> PersistedState {
        guard let state else { return .default }

        let language = UIHelpers.isSupportedLearningLanguage(state.settings.targetLanguage)
            ? state.settings.targetLanguage
            : AppSettings.default.targetLanguage
        let normalizedRecentKnotsCount = max(1, min(5, state.settings.recentKnotsVisibleCount))
        let normalizedAllKnotsCollapsedCount = max(5, min(30, state.settings.allKnotsCollapsedCount))
        let normalizedEchoSentenceLimit = max(5, min(10, state.settings.echoSentenceLimit))
        let normalizedRecentEchos = hydrateEchoSelectionWords(
            normalizedUniqueEchos(state.recentEchos, maxCount: 5),
            vocab: state.vocab
        )
        let normalizedFavoriteEchos = hydrateEchoSelectionWords(
            normalizedUniqueEchos(state.favoriteEchos, maxCount: 5),
            vocab: state.vocab
        )
        let normalizedEchoLabRuns = normalizedEchoLabRuns(state.echoLabRuns, maxCount: 30)
        let normalizedEchoLabLibrary = normalizedEchoLabLibrary(state.echoLabLibrary, maxCount: 300)

        return PersistedState(
            vocab: state.vocab,
            settings: AppSettings(
                targetLanguage: language,
                aiQuotaExceeded: state.settings.aiQuotaExceeded,
                showRecentPreview: state.settings.showRecentPreview,
                onboardingSeen: state.settings.onboardingSeen,
                showStoryCard: state.settings.showStoryCard,
                reliabilityNotesSeen: state.settings.reliabilityNotesSeen,
                appLanguage: state.settings.appLanguage,
                fontScale: state.settings.fontScale,
                proficiencyLevel: state.settings.proficiencyLevel,
                themeMode: state.settings.themeMode,
                recentKnotsVisibleCount: normalizedRecentKnotsCount,
                allKnotsCollapsedCount: normalizedAllKnotsCollapsedCount,
                echoSentenceLimit: normalizedEchoSentenceLimit,
                dailyAutoFillCount: state.settings.dailyAutoFillCount,
                dailyEchoCount: state.settings.dailyEchoCount,
                dailyAICallDate: state.settings.dailyAICallDate
            ),
            recentEchos: normalizedRecentEchos,
            favoriteEchos: normalizedFavoriteEchos,
            echoLabRuns: normalizedEchoLabRuns,
            echoLabLibrary: normalizedEchoLabLibrary
        )
    }

    private func normalizedUniqueEchos(_ echos: [EchoStory], maxCount: Int) -> [EchoStory] {
        let sorted = echos.sorted { $0.createdAt > $1.createdAt }
        var seen = Set<String>()
        var unique: [EchoStory] = []

        for echo in sorted {
            guard !seen.contains(echo.id) else { continue }
            seen.insert(echo.id)
            unique.append(echo)
            if unique.count == maxCount {
                break
            }
        }

        return unique
    }

    private func hydrateEchoSelectionWords(_ echos: [EchoStory], vocab: [WordEntry]) -> [EchoStory] {
        let wordsByID = Dictionary(uniqueKeysWithValues: vocab.map { ($0.id, $0.word) })

        return echos.map { echo in
            guard echo.selectedWords.isEmpty, !echo.selectedWordIDs.isEmpty else {
                return echo
            }

            var hydrated = echo
            hydrated.selectedWords = echo.selectedWordIDs.compactMap { wordsByID[$0] }
            return hydrated
        }
    }

    private func normalizedEchoLabRuns(_ runs: [EchoLabRun], maxCount: Int) -> [EchoLabRun] {
        let sorted = runs.sorted { $0.createdAt > $1.createdAt }
        var seen = Set<String>()
        var unique: [EchoLabRun] = []

        for run in sorted {
            guard !seen.contains(run.id) else { continue }
            let cleanedSentences = run.sentences.compactMap { $0.normalizedForLearning() }
            guard !cleanedSentences.isEmpty else { continue }

            seen.insert(run.id)
            var cleanedRun = run
            cleanedRun.sentences = cleanedSentences
            unique.append(cleanedRun)
            if unique.count == maxCount {
                break
            }
        }
        return unique
    }

    private func normalizedEchoLabLibrary(_ items: [EchoLabLibraryItem], maxCount: Int) -> [EchoLabLibraryItem] {
        let sorted = items.sorted { $0.savedAt > $1.savedAt }
        var seenFingerprints = Set<String>()
        var unique: [EchoLabLibraryItem] = []

        for item in sorted {
            guard let cleanedSentence = item.sentence.normalizedForLearning() else {
                continue
            }
            var cleanedItem = item
            cleanedItem.sentence = cleanedSentence

            let fingerprint = cleanedItem.sentence.fingerprint
            guard !seenFingerprints.contains(fingerprint) else { continue }
            seenFingerprints.insert(fingerprint)
            unique.append(cleanedItem)
            if unique.count == maxCount {
                break
            }
        }
        return unique
    }
}
