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

    private var initialized = false

    var locale: AppLocale {
        I18n.resolveLocale(settings.appLanguage)
    }

    init() {
        Task { await loadState() }
    }

    func setScreen(_ screen: Screen) {
        currentScreen = screen
    }

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        mutate(&settings)
        persist()
    }

    func markAIQuotaExceeded() {
        settings.aiQuotaExceeded = true
        persist()
    }

    func closeWalkthrough(goToAdd: Bool) {
        showWalkthrough = false
        settings.onboardingSeen = true
        currentScreen = goToAdd ? .add : .dashboard
        persist()
    }

    func replayWalkthrough() {
        showWalkthrough = true
    }

    func addWord(_ draft: WordDraft) {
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
                let expansion = try await AIService.expandWord(word: entry.word, language: entry.language)
                if let idx = vocab.firstIndex(where: { $0.id == entry.id }) {
                    vocab[idx].aiExpansion = expansion
                    persist()
                }
            } catch {
                if AIService.isQuotaExceededError(error) {
                    markAIQuotaExceeded()
                }
                print("Linguistic expansion failed: \(error.localizedDescription)")
            }
        }
    }

    func deleteWord(_ id: String) {
        vocab.removeAll { $0.id == id }
        persist()
    }

    private func persist() {
        guard initialized else { return }
        let snapshot = PersistedState(vocab: vocab, settings: settings)
        Task {
            await AppStorage.shared.saveAppState(snapshot)
        }
    }

    private func loadState() async {
        let state = await AppStorage.shared.loadAppState()
        vocab = state.vocab
        settings = state.settings
        initialized = true

        if !state.settings.onboardingSeen {
            showWalkthrough = true
        }
    }
}
