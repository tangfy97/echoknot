import Foundation
import Observation
import OSLog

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

    /// Full entries left today, when the server counts them apart.
    var fullEntriesLeft: Int? { quota?.full?.remaining }
    var fullEntryLimit: Int {
        quota?.full?.limit ?? (isPremium() ? AILimits.premiumFullEntries : AILimits.freeFullEntries)
    }
    var storiesLeft: Int { quota?.echo.remaining ?? storyLimit }
    var practiceLeft: Int { quota?.practice?.remaining ?? AILimits.premiumPractice }
    var checksLeft: Int { quota?.check?.remaining ?? AILimits.premiumChecks }

    /// Recall exercises written this session, by story. Kept in memory only: a story's record
    /// syncs, and exercises are quick to write again.
    private(set) var practiceByEchoID: [String: [PracticeItem]] = [:]

    /// Asks the server for today's use. Safe to call often; does nothing without consent.
    func refreshQuota() {
        guard isAllowed else { return }
        Task {
            if let quota = try? await gateway.fetchQuota() {
                self.quota = quota
            }
        }
    }

    @ObservationIgnored private let log = Logger(subsystem: "com.tangspark.echoknot", category: "AI")

    private func record(_ error: Error) {
        log.error("AI request failed: \(String(describing: error), privacy: .public)")
        if case let .quotaExceeded(quota?) = error as? AIRequestError {
            self.quota = quota
        }
    }

    /// What AI knows about a word: basic (meaning, example) or full. Spends one fill.
    func lookUp(word: String, language: LearningLanguage, detail: AIDetail = .full) async throws -> EnrichResult {
        guard isAllowed else { throw AIRequestError.consentRequired }
        do {
            let (result, quota) = try await gateway.enrich(word, language, learner(), library.preferences.level, detail)
            if let quota { self.quota = quota }
            return result
        } catch {
            record(error)
            throw error
        }
    }

    /// Fills a saved knot from AI. Without `overwrite`, fields the learner wrote stay. A knot that
    /// had no meaning yet also takes AI's spelling of the word ("AUtO" → "auto").
    func fill(knotID: String, detail: AIDetail, overwrite: Bool) async throws {
        guard let knot = library.knot(id: knotID), !fillingKnotIDs.contains(knotID) else { return }
        fillingKnotIDs.insert(knotID)
        defer { fillingKnotIDs.remove(knotID) }
        let result = try await lookUp(word: knot.word, language: knot.language, detail: detail)
        // The knot may have changed or been deleted while the request ran.
        guard var current = library.knot(id: knotID) else { return }
        // "fietsen" becomes "fiets", unless fiets is already a knot of its own.
        let twin = result.lemma.flatMap { library.knot(matching: $0, language: current.language) }
        current.apply(result, overwrite: overwrite, adoptLemma: knot.needsMeaning && current.word == knot.word && (twin == nil || twin?.id == knotID))
        library.updateKnot(current)
    }

    /// After capture: the meaning and an example, quickly. Grammar and the rest are on request.
    func fillAfterCapture(knotID: String) {
        guard isAllowed, fillsLeft > 0, library.knot(id: knotID)?.needsMeaning == true else { return }
        Task { try? await fill(knotID: knotID, detail: .basic, overwrite: false) }
    }

    /// Finishes fills that didn't complete (the app was closed, or the network dropped): knots
    /// captured in the last two days that still have no meaning.
    func resumePendingFills() {
        guard isAllowed else { return }
        let since = Date.now.addingTimeInterval(-2 * 24 * 3600)
        let pending = library.knots
            .filter { $0.needsMeaning && $0.createdAt > since && !fillingKnotIDs.contains($0.id) }
            .prefix(5)
            .map(\.id)
        guard !pending.isEmpty else { return }
        Task {
            for id in pending where fillsLeft > 0 {
                try? await fill(knotID: id, detail: .basic, overwrite: false)
            }
        }
    }

    /// New recall exercises for up to 3 of a story's words, picked at random. Spends one practice.
    @discardableResult
    func writePractice(for echo: Echo) async throws -> [PracticeItem] {
        guard isAllowed else { throw AIRequestError.consentRequired }
        let words = Array(echo.words.shuffled().prefix(3))
        guard !words.isEmpty else { throw AIRequestError.invalidInput("") }
        do {
            let (result, quota) = try await gateway.practice(words, echo.language, learner(), library.preferences.level)
            if let quota { self.quota = quota }
            guard !result.items.isEmpty else { throw AIRequestError.unavailable }
            practiceByEchoID[echo.id] = result.items
            return result.items
        } catch {
            record(error)
            throw error
        }
    }

    /// Checks the learner's own sentence with a knot's word. Spends one check.
    func check(sentence: String, for knot: Knot) async throws -> SentenceCheck {
        guard isAllowed else { throw AIRequestError.consentRequired }
        do {
            let (result, quota) = try await gateway.check(knot.word, sentence, knot.language, learner(), library.preferences.level)
            if let quota { self.quota = quota }
            return result
        } catch {
            record(error)
            throw error
        }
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
