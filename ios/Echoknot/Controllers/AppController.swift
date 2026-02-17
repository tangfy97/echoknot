import Foundation
import SwiftUI

@MainActor
final class AppController: ObservableObject {
    enum Screen: String {
        case dashboard
        case add
        case echo
        case settings
    }

    @Published var vocab: [WordEntry] = []
    @Published var settings: AppSettings = .default
    @Published var recentEchos: [EchoStory] = []
    @Published var favoriteEchos: [EchoStory] = []
    @Published var showWalkthrough = false
    @Published var currentScreen: Screen = .dashboard

    private let stateStore: any AppStateStore
    private let aiClient: AIClient
    private var initialized = false
    private var hasStartedLoading = false
    private var didMutateBeforeHydration = false
    private var persistSequence: UInt64 = 0

    var locale: AppLocale {
        I18n.resolveLocale(settings.appLanguage)
    }

    init(
        stateStore: any AppStateStore = AppStorage.shared,
        aiClient: AIClient = .live,
        initialState: PersistedState? = nil
    ) {
        self.stateStore = stateStore
        self.aiClient = aiClient
        if let initialState {
            self.vocab = initialState.vocab.sorted { $0.createdAt > $1.createdAt }
            self.settings = initialState.settings
            self.recentEchos = Self.normalizedRecentEchos(initialState.recentEchos)
            self.favoriteEchos = Self.normalizedFavoriteEchos(initialState.favoriteEchos)
            self.showWalkthrough = !initialState.settings.onboardingSeen
            self.initialized = true
        }
    }

    func start() {
        guard !hasStartedLoading else { return }
        hasStartedLoading = true
        Task { await loadState() }
    }

    func setScreen(_ screen: Screen) {
        currentScreen = screen
    }

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        markStateMutation()
        mutate(&settings)
        persist()
    }

    func markAIQuotaExceeded() {
        markStateMutation()
        settings.aiQuotaExceeded = true
        persist()
    }

    func closeWalkthrough(goToAdd: Bool) {
        markStateMutation()
        showWalkthrough = false
        settings.onboardingSeen = true
        currentScreen = goToAdd ? .add : .dashboard
        persist()
    }

    func replayWalkthrough() {
        showWalkthrough = true
    }

    func addWord(_ draft: WordDraft) {
        markStateMutation()
        let entry = WordEntry(
            id: UUID().uuidString,
            word: draft.word,
            translation: draft.translation,
            sampleUsage: draft.sampleUsage.isEmpty ? nil : draft.sampleUsage,
            sampleUsageTranslation: draft.sampleUsageTranslation.isEmpty ? nil : draft.sampleUsageTranslation,
            context: draft.context.isEmpty ? nil : draft.context,
            language: draft.language,
            createdAt: Int64(Date().timeIntervalSince1970 * 1000),
            tags: draft.tags,
            aiExpansion: nil
        )

        vocab.insert(entry, at: 0)
        persist()

        Task {
            do {
                let expansion = try await aiClient.expandWord(entry.word, entry.language)
                if let idx = vocab.firstIndex(where: { $0.id == entry.id }) {
                    vocab[idx].aiExpansion = expansion
                    persist()
                }
            } catch {
                if aiClient.isQuotaExceededError(error) {
                    markAIQuotaExceeded()
                }
            }
        }
    }

    func deleteWord(_ id: String) {
        markStateMutation()
        vocab.removeAll { $0.id == id }
        persist()
    }

    @discardableResult
    func saveGeneratedEcho(story: String, language: String, selectedWords: [WordEntry]) -> EchoStory {
        markStateMutation()
        let parsed = UIHelpers.splitEchoStory(story)
        let echo = EchoStory(
            id: UUID().uuidString,
            language: language,
            sourceStory: parsed.source,
            englishStory: parsed.english,
            selectedWordIDs: selectedWords.map(\.id),
            selectedWords: selectedWords.map(\.word),
            createdAt: Int64(Date().timeIntervalSince1970 * 1000)
        )
        recentEchos = Self.normalizedRecentEchos([echo] + recentEchos)
        persist()
        return echo
    }

    @discardableResult
    func toggleFavoriteEcho(id: String) -> Bool {
        markStateMutation()

        if let index = favoriteEchos.firstIndex(where: { $0.id == id }) {
            favoriteEchos.remove(at: index)
            persist()
            return true
        }

        guard let candidate = recentEchos.first(where: { $0.id == id }) else {
            return false
        }
        guard favoriteEchos.count < 5 else {
            return false
        }

        favoriteEchos = Self.normalizedFavoriteEchos([candidate] + favoriteEchos)
        persist()
        return true
    }

    func exportAllKnots() -> URL? {
        let isoFormatter = ISO8601DateFormatter()
        let now = Date()
        let sortedVocab = vocab
        let languageCounts = Dictionary(grouping: sortedVocab, by: \.language)
            .map { KnotExportSnapshot.LanguageSummary(language: $0.key, count: $0.value.count) }
            .sorted { lhs, rhs in
                if lhs.count == rhs.count {
                    return lhs.language < rhs.language
                }
                return lhs.count > rhs.count
            }

        let snapshot = KnotExportSnapshot(
            format: "echoknot.export.v2",
            exportedAt: isoFormatter.string(from: now),
            summary: KnotExportSnapshot.Summary(
                totalKnots: sortedVocab.count,
                totalRecentEchos: recentEchos.count,
                totalFavoriteEchos: favoriteEchos.count,
                languages: languageCounts
            ),
            settings: settings,
            knots: sortedVocab.map { entry in
                KnotExportSnapshot.ExportedKnot(
                    id: entry.id,
                    language: entry.language,
                    word: entry.word,
                    translation: entry.translation,
                    sampleUsage: entry.sampleUsage,
                    sampleUsageTranslation: entry.sampleUsageTranslation,
                    context: entry.context,
                    tags: entry.tags,
                    capturedAtMs: entry.createdAt,
                    capturedAtISO8601: isoFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(entry.createdAt) / 1000)),
                    aiContext: entry.aiExpansion
                )
            },
            echoes: KnotExportSnapshot.EchoSection(
                recent: recentEchos.map { echo in
                    KnotExportSnapshot.ExportedEcho(
                        id: echo.id,
                        language: echo.language,
                        sourceStory: echo.sourceStory,
                        englishStory: echo.englishStory,
                        selectedWordIDs: echo.selectedWordIDs,
                        selectedWords: echo.selectedWords,
                        createdAtMs: echo.createdAt,
                        createdAtISO8601: isoFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(echo.createdAt) / 1000))
                    )
                },
                favorites: favoriteEchos.map { echo in
                    KnotExportSnapshot.ExportedEcho(
                        id: echo.id,
                        language: echo.language,
                        sourceStory: echo.sourceStory,
                        englishStory: echo.englishStory,
                        selectedWordIDs: echo.selectedWordIDs,
                        selectedWords: echo.selectedWords,
                        createdAtMs: echo.createdAt,
                        createdAtISO8601: isoFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(echo.createdAt) / 1000))
                    )
                }
            )
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]

        guard let data = try? encoder.encode(snapshot) else { return nil }
        let timestamp = Int64(now.timeIntervalSince1970)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("echoknot-exports", isDirectory: true)
        let fileURL = folder.appendingPathComponent("echoknot-export-\(timestamp).json")

        do {
            if !FileManager.default.fileExists(atPath: folder.path) {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            }
            try data.write(to: fileURL, options: .atomic)
            return fileURL
        } catch {
            return nil
        }
    }

    private func persist() {
        guard initialized else { return }
        persistSequence += 1
        let sequence = persistSequence
        let snapshot = PersistedState(
            vocab: vocab,
            settings: settings,
            recentEchos: recentEchos,
            favoriteEchos: favoriteEchos
        )
        Task { [stateStore] in
            await stateStore.saveAppState(snapshot, sequence: sequence)
        }
    }

    func flushPersistence() async {
        guard initialized else { return }
        persistSequence += 1
        let sequence = persistSequence
        let snapshot = PersistedState(
            vocab: vocab,
            settings: settings,
            recentEchos: recentEchos,
            favoriteEchos: favoriteEchos
        )
        await stateStore.saveAppState(snapshot, sequence: sequence)
    }

    private func loadState() async {
        let state = await stateStore.loadAppState()
        if !didMutateBeforeHydration {
            vocab = state.vocab.sorted { $0.createdAt > $1.createdAt }
            settings = state.settings
            recentEchos = Self.normalizedRecentEchos(state.recentEchos)
            favoriteEchos = Self.normalizedFavoriteEchos(state.favoriteEchos)
            if !state.settings.onboardingSeen {
                showWalkthrough = true
            }
        }
        initialized = true
    }

    private func markStateMutation() {
        if initialized {
            didMutateBeforeHydration = true
        }
    }

    private static func normalizedRecentEchos(_ echos: [EchoStory]) -> [EchoStory] {
        normalizedUniqueEchos(echos, maxCount: 3)
    }

    private static func normalizedFavoriteEchos(_ echos: [EchoStory]) -> [EchoStory] {
        normalizedUniqueEchos(echos, maxCount: 5)
    }

    private static func normalizedUniqueEchos(_ echos: [EchoStory], maxCount: Int) -> [EchoStory] {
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
}

private struct KnotExportSnapshot: Codable {
    struct Summary: Codable {
        let totalKnots: Int
        let totalRecentEchos: Int
        let totalFavoriteEchos: Int
        let languages: [LanguageSummary]
    }

    struct LanguageSummary: Codable {
        let language: String
        let count: Int
    }

    struct ExportedKnot: Codable {
        let id: String
        let language: String
        let word: String
        let translation: String
        let sampleUsage: String?
        let sampleUsageTranslation: String?
        let context: String?
        let tags: [String]
        let capturedAtMs: Int64
        let capturedAtISO8601: String
        let aiContext: WordEntry.AIExpansion?
    }

    struct ExportedEcho: Codable {
        let id: String
        let language: String
        let sourceStory: String
        let englishStory: String
        let selectedWordIDs: [String]
        let selectedWords: [String]
        let createdAtMs: Int64
        let createdAtISO8601: String
    }

    struct EchoSection: Codable {
        let recent: [ExportedEcho]
        let favorites: [ExportedEcho]
    }

    let format: String
    let exportedAt: String
    let summary: Summary
    let settings: AppSettings
    let knots: [ExportedKnot]
    let echoes: EchoSection
}
