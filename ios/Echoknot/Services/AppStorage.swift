import Foundation

actor AppStorage {
    static let shared = AppStorage()

    private let fallbackKey = "echoknot_state"

    private var stateFileURL: URL? {
        do {
            let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            let folder = base.appendingPathComponent("echoknot", isDirectory: true)
            if !FileManager.default.fileExists(atPath: folder.path) {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            }
            return folder.appendingPathComponent("state.json")
        } catch {
            return nil
        }
    }

    func loadAppState() -> PersistedState {
        let fileState = normalize(readFromFile())
        if !fileState.vocab.isEmpty || fileState.settings.targetLanguage != AppSettings.default.targetLanguage {
            return fileState
        }

        let defaultsState = normalize(readFromDefaults())
        if !defaultsState.vocab.isEmpty || defaultsState.settings.targetLanguage != AppSettings.default.targetLanguage {
            saveToFile(defaultsState)
            return defaultsState
        }

        return .default
    }

    func saveAppState(_ state: PersistedState) {
        let snapshot = normalize(state)
        let wroteFile = saveToFile(snapshot)
        if !wroteFile {
            saveToDefaults(snapshot)
        } else {
            saveToDefaults(snapshot)
        }
    }

    private func readFromFile() -> PersistedState? {
        guard let stateFileURL else { return nil }
        do {
            let data = try Data(contentsOf: stateFileURL)
            return try JSONDecoder().decode(PersistedState.self, from: data)
        } catch {
            return nil
        }
    }

    @discardableResult
    private func saveToFile(_ state: PersistedState) -> Bool {
        guard let stateFileURL else { return false }
        do {
            let data = try JSONEncoder().encode(state)
            try data.write(to: stateFileURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    private func readFromDefaults() -> PersistedState? {
        guard let data = UserDefaults.standard.data(forKey: fallbackKey) else { return nil }
        return try? JSONDecoder().decode(PersistedState.self, from: data)
    }

    private func saveToDefaults(_ state: PersistedState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        UserDefaults.standard.set(data, forKey: fallbackKey)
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
