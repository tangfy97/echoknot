import Foundation
import Observation

/// AI for the UI: fills knots, writes stories, and tracks today's use as the server reports it.
/// Nothing is sent unless the learner has allowed AI.
@MainActor
@Observable
final class AIModel {
    private(set) var quota: AIQuotaStatus?
    /// Knots being filled right now, so their rows can show progress.
    private(set) var fillingKnotIDs: Set<String> = []

    @ObservationIgnored private let gateway: AIGateway
    @ObservationIgnored private let library: LibraryStore
    @ObservationIgnored private let learner: () -> LearnerLocale
    @ObservationIgnored var isPremium: () -> Bool = { false }

    init(gateway: AIGateway, library: LibraryStore, learner: @escaping () -> LearnerLocale = { .current }) {
        self.gateway = gateway
        self.library = library
        self.learner = learner
    }

    var isAllowed: Bool { library.preferences.aiConsent == .granted }

    var fillLimit: Int {
        quota?.enrich.limit ?? (isPremium() ? AILimits.premiumFills : AILimits.freeFills)
    }

    var storyLimit: Int {
        quota?.echo.limit ?? (isPremium() ? AILimits.premiumStories : AILimits.freeStories)
    }

    var fillsLeft: Int { quota?.enrich.remaining ?? fillLimit }
    var storiesLeft: Int { quota?.echo.remaining ?? storyLimit }

    /// Asks the server for today's use. Safe to call often; does nothing without consent.
    func refreshQuota() {
        guard isAllowed else { return }
        Task {
            if let quota = try? await gateway.fetchQuota() {
                self.quota = quota
            }
        }
    }

    private func record(_ error: Error) {
        if case let .quotaExceeded(quota?) = error as? AIRequestError {
            self.quota = quota
        }
    }

    /// Meaning, example, grammar and details for a word. Spends one fill.
    func lookUp(word: String, language: LearningLanguage) async throws -> EnrichResult {
        guard isAllowed else { throw AIRequestError.consentRequired }
        do {
            let (result, quota) = try await gateway.enrich(word, language, learner(), library.preferences.level)
            if let quota { self.quota = quota }
            return result
        } catch {
            record(error)
            throw error
        }
    }

    /// Fills a saved knot from AI. Without `overwrite`, fields the learner wrote stay.
    func fill(knotID: String, overwrite: Bool) async throws {
        guard let knot = library.knot(id: knotID) else { return }
        fillingKnotIDs.insert(knotID)
        defer { fillingKnotIDs.remove(knotID) }
        let result = try await lookUp(word: knot.word, language: knot.language)
        // The knot may have changed or been deleted while the request ran.
        guard var current = library.knot(id: knotID) else { return }
        current.apply(result, overwrite: overwrite)
        library.updateKnot(current)
    }

    /// After capture: fills a knot that has no meaning yet, if AI is allowed and fills are left.
    func fillAfterCapture(knotID: String) {
        guard isAllowed, fillsLeft > 0, library.knot(id: knotID)?.needsMeaning == true else { return }
        Task { try? await fill(knotID: knotID, overwrite: false) }
    }

    /// Writes a story from up to 8 knots and saves it.
    func writeStory(from knots: [Knot]) async throws -> Echo {
        guard isAllowed else { throw AIRequestError.consentRequired }
        let chosen = Array(knots.prefix(8))
        guard let language = chosen.first?.language else { throw AIRequestError.invalidInput("") }
        let preferences = library.preferences
        do {
            let (result, quota) = try await gateway.generateEcho(
                chosen.map(\.word), language, learner(), preferences.level, preferences.echoSentences
            )
            if let quota { self.quota = quota }
            return library.addEcho(Echo(
                language: language,
                story: result.story,
                translation: result.translation,
                knotIDs: chosen.map(\.id),
                words: chosen.map(\.word)
            ))
        } catch {
            record(error)
            throw error
        }
    }
}
