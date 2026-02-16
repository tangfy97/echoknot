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
            format: "echoknot.export.v1",
            exportedAt: isoFormatter.string(from: now),
            summary: KnotExportSnapshot.Summary(
                totalKnots: sortedVocab.count,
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
            }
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
        let snapshot = PersistedState(vocab: vocab, settings: settings)
        Task { [stateStore] in
            await stateStore.saveAppState(snapshot, sequence: sequence)
        }
    }

    func flushPersistence() async {
        guard initialized else { return }
        persistSequence += 1
        let sequence = persistSequence
        let snapshot = PersistedState(vocab: vocab, settings: settings)
        await stateStore.saveAppState(snapshot, sequence: sequence)
    }

    private func loadState() async {
        let state = await stateStore.loadAppState()
        if !didMutateBeforeHydration {
            vocab = state.vocab.sorted { $0.createdAt > $1.createdAt }
            settings = state.settings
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
}

private struct KnotExportSnapshot: Codable {
    struct Summary: Codable {
        let totalKnots: Int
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

    let format: String
    let exportedAt: String
    let summary: Summary
    let settings: AppSettings
    let knots: [ExportedKnot]
}
