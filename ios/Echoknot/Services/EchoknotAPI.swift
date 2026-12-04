import FirebaseAppCheck
import OSLog
import Foundation

// Client for the Echoknot API v1 (tang-spark.no/echoknot/api/v1). The app sends structured
// input; prompts, daily limits and Premium checks live on the server.

struct AIQuotaStatus: Codable, Equatable, Sendable {
    struct Bucket: Codable, Equatable, Sendable {
        let used: Int
        let limit: Int
        let remaining: Int
    }

    let tier: String
    let enrich: Bucket
    let echo: Bucket
    /// Full entries (grammar, phrases, origin). Servers before 2.1 count them under `enrich`.
    var full: Bucket? = nil
    /// Recall practice and sentence checks, Premium only. Servers before 2.2 have neither.
    var practice: Bucket? = nil
    var check: Bucket? = nil
}

/// Everything the server knows about a word. `sampleUsage` doubles as the example sentence.
/// How much AI writes about a word. Basic is quick and comes first; full adds grammar forms,
/// phrases, similar words and origin.
enum AIDetail: String, Codable, Sendable {
    case basic, full
}

struct EnrichResult: Codable, Equatable, Sendable {
    /// The word's dictionary form, with casing and obvious typos fixed ("AUtO" → "auto").
    let lemma: String?
    let translation: String
    let sampleUsage: String
    let sampleUsageTranslation: String
    let exampleClauses: [String]
    let etymology: String
    let synonyms: [String]
    let grammar: WordGrammarInfo?

    init(
        lemma: String? = nil,
        translation: String,
        sampleUsage: String = "",
        sampleUsageTranslation: String = "",
        exampleClauses: [String] = [],
        etymology: String = "",
        synonyms: [String] = [],
        grammar: WordGrammarInfo? = nil
    ) {
        self.lemma = lemma
        self.translation = translation
        self.sampleUsage = sampleUsage
        self.sampleUsageTranslation = sampleUsageTranslation
        self.exampleClauses = exampleClauses
        self.etymology = etymology
        self.synonyms = synonyms
        self.grammar = grammar
    }

    private enum CodingKeys: String, CodingKey {
        case lemma, translation, sampleUsage, sampleUsageTranslation, exampleClauses, etymology, synonyms, grammar
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        lemma = try c.decodeIfPresent(String.self, forKey: .lemma)
        translation = try c.decodeIfPresent(String.self, forKey: .translation) ?? ""
        sampleUsage = try c.decodeIfPresent(String.self, forKey: .sampleUsage) ?? ""
        sampleUsageTranslation = try c.decodeIfPresent(String.self, forKey: .sampleUsageTranslation) ?? ""
        exampleClauses = try c.decodeIfPresent([String].self, forKey: .exampleClauses) ?? []
        etymology = try c.decodeIfPresent(String.self, forKey: .etymology) ?? ""
        synonyms = try c.decodeIfPresent([String].self, forKey: .synonyms) ?? []
        grammar = try c.decodeIfPresent(WordGrammarInfo.self, forKey: .grammar)
    }
}

/// A natural voice reading a text: MP3 audio and when each word starts.
struct SpokenAudio: Sendable {
    struct Mark: Codable, Equatable, Sendable {
        /// When the word starts, in seconds into the audio.
        let start: TimeInterval
        /// The word, as UTF-16 offsets into the text that was sent.
        let range: NSRange
    }

    let audio: Data
    let marks: [Mark]
}

struct EchoResult: Codable, Equatable, Sendable {
    let story: String
    let translation: String
}

enum AIRequestError: LocalizedError, Equatable {
    /// Today's limit for this action is used up. Carries the server's numbers when it sent them.
    case quotaExceeded(AIQuotaStatus?)
    /// Rate limited or temporarily overloaded; worth retrying in a minute.
    case busy
    case unauthorized
    case invalidInput(String)
    case unavailable
    case offline
    /// The learner hasn't allowed AI yet. Never sent; the app asks first.
    case consentRequired
    /// Part of Premium; the app normally opens the paywall before asking.
    case premiumRequired

    var errorDescription: String? {
        switch self {
        case .quotaExceeded:
            String(localized: "You've used today's AI for this. It resets at midnight.")
        case .busy:
            String(localized: "AI is busy right now. Try again in a minute.")
        case .unauthorized:
            String(localized: "Echoknot couldn't sign in to its server. Try again in a moment.")
        case let .invalidInput(message):
            message
        case .unavailable:
            String(localized: "AI is unavailable right now. Try again later.")
        case .offline:
            String(localized: "You're offline. Connect to the internet and try again.")
        case .consentRequired:
            String(localized: "Allow AI in Settings to use this.")
        case .premiumRequired:
            String(localized: "This is part of Echoknot Premium.")
        }
    }
}

/// The AI operations the app uses. Closures so tests can replace any of them.
struct AIGateway: Sendable {
    let enrich: @Sendable (_ word: String, _ language: LearningLanguage, _ learner: LearnerLocale, _ level: ProficiencyLevel, _ detail: AIDetail) async throws -> (EnrichResult, AIQuotaStatus?)
    let generateEcho: @Sendable (_ words: [String], _ language: LearningLanguage, _ learner: LearnerLocale, _ level: ProficiencyLevel, _ sentences: Int) async throws -> (EchoResult, AIQuotaStatus?)
    let practice: @Sendable (_ words: [String], _ language: LearningLanguage, _ learner: LearnerLocale, _ level: ProficiencyLevel) async throws -> (PracticeResult, AIQuotaStatus?)
    let check: @Sendable (_ word: String, _ sentence: String, _ language: LearningLanguage, _ learner: LearnerLocale, _ level: ProficiencyLevel) async throws -> (SentenceCheck, AIQuotaStatus?)
    let fetchQuota: @Sendable () async throws -> AIQuotaStatus

    static let live: AIGateway = {
        let client = EchoknotAPIClient.live
        return AIGateway(
            enrich: { word, language, learner, level, detail in
                try await client.enrich(word: word, language: language, learner: learner, level: level, detail: detail)
            },
            generateEcho: { words, language, learner, level, sentences in
                try await client.generateEcho(words: words, language: language, learner: learner, level: level, sentences: sentences)
            },
            practice: { words, language, learner, level in
                try await client.practice(words: words, language: language, learner: learner, level: level)
            },
            check: { word, sentence, language, learner, level in
                try await client.check(word: word, sentence: sentence, language: language, learner: learner, level: level)
            },
            fetchQuota: {
                try await client.fetchQuota()
            }
        )
    }()
}

struct EchoknotAPIClient: Sendable {
    static let defaultBaseURL = URL(string: "https://tang-spark.no/echoknot/api/v1")!

    let baseURL: URL
    let session: URLSession
    /// A Firebase ID token. `forceRefresh` is set on the retry after a 401.
    let idToken: @Sendable (_ forceRefresh: Bool) async throws -> String
    let appCheckToken: @Sendable () async -> String?
    /// The signed StoreKit 2 transaction (and renewal info in a grace period) for an active
    /// Premium subscription, if any.
    let entitlement: @Sendable () async -> PremiumProof?
    let timeZone: @Sendable () -> String

    static let live = EchoknotAPIClient(
        baseURL: ProcessInfo.processInfo.environment["ECHOKNOT_API_BASE_URL"].flatMap(URL.init(string:)) ?? defaultBaseURL,
        session: .shared,
        idToken: { forceRefresh in try await FirebaseAuthService.shared.idToken(forceRefresh: forceRefresh) },
        appCheckToken: liveAppCheckToken,
        entitlement: { await PremiumEntitlementService.shared.currentProof() },
        timeZone: { TimeZone.current.identifier }
    )

    /// App Check token, or nil after 3 seconds. The server accepts requests without one until
    /// enforcement is switched on.
    static let liveAppCheckToken: @Sendable () async -> String? = {
        await withTaskGroup(of: String?.self) { group in
            group.addTask { try? await AppCheck.appCheck().token(forcingRefresh: false).token }
            group.addTask {
                try? await Task.sleep(for: .seconds(3))
                return nil
            }
            let token = await group.next() ?? nil
            group.cancelAll()
            return token
        }
    }

    // MARK: Operations

    private struct EnrichBody: Encodable {
        let word: String
        let language: String
        let learnerLocale: String
        let level: String
        let detail: String
    }

    private struct EchoBody: Encodable {
        let words: [String]
        let language: String
        let learnerLocale: String
        let level: String
        let sentences: Int
    }

    private struct PracticeBody: Encodable {
        let words: [String]
        let language: String
        let learnerLocale: String
        let level: String
    }

    private struct CheckBody: Encodable {
        let word: String
        let sentence: String
        let language: String
        let learnerLocale: String
        let level: String
    }

    private struct SpeakBody: Encodable {
        let text: String
        let voice: String
    }

    private struct SpeakEnvelope: Decodable {
        let audio: String
        /// [start ms, UTF-16 offset, UTF-16 length] per word.
        let marks: [[Int]]
    }

    private struct ResultEnvelope<Result: Decodable>: Decodable {
        let result: Result
        let quota: AIQuotaStatus?
    }

    private struct QuotaEnvelope: Decodable {
        let quota: AIQuotaStatus
    }

    private struct ErrorEnvelope: Decodable {
        struct Detail: Decodable {
            let code: String?
            let message: String?
        }

        let error: Detail?
        let quota: AIQuotaStatus?
    }

    func enrich(word: String, language: LearningLanguage, learner: LearnerLocale, level: ProficiencyLevel, detail: AIDetail = .full) async throws -> (EnrichResult, AIQuotaStatus?) {
        let body = EnrichBody(word: word, language: language.apiName, learnerLocale: learner.apiCode, level: level.rawValue, detail: detail.rawValue)
        let envelope: ResultEnvelope<EnrichResult> = try await send("enrich", method: "POST", body: body)
        return (envelope.result, envelope.quota)
    }

    func generateEcho(words: [String], language: LearningLanguage, learner: LearnerLocale, level: ProficiencyLevel, sentences: Int) async throws -> (EchoResult, AIQuotaStatus?) {
        let body = EchoBody(words: words, language: language.apiName, learnerLocale: learner.apiCode, level: level.rawValue, sentences: sentences)
        let envelope: ResultEnvelope<EchoResult> = try await send("echo", method: "POST", body: body)
        return (envelope.result, envelope.quota)
    }

    func practice(words: [String], language: LearningLanguage, learner: LearnerLocale, level: ProficiencyLevel) async throws -> (PracticeResult, AIQuotaStatus?) {
        let body = PracticeBody(words: words, language: language.apiName, learnerLocale: learner.apiCode, level: level.rawValue)
        let envelope: ResultEnvelope<PracticeResult> = try await send("practice", method: "POST", body: body)
        return (envelope.result, envelope.quota)
    }

    func check(word: String, sentence: String, language: LearningLanguage, learner: LearnerLocale, level: ProficiencyLevel) async throws -> (SentenceCheck, AIQuotaStatus?) {
        let body = CheckBody(word: word, sentence: sentence, language: language.apiName, learnerLocale: learner.apiCode, level: level.rawValue)
        let envelope: ResultEnvelope<SentenceCheck> = try await send("check", method: "POST", body: body)
        return (envelope.result, envelope.quota)
    }

    /// `text` read by a natural voice. The server caches each reading, so a repeat is free.
    func speak(text: String, voice: String) async throws -> SpokenAudio {
        let envelope: SpeakEnvelope = try await send("speak", method: "POST", body: SpeakBody(text: text, voice: voice))
        guard let audio = Data(base64Encoded: envelope.audio), !audio.isEmpty else { throw AIRequestError.unavailable }
        let marks = envelope.marks.compactMap { mark -> SpokenAudio.Mark? in
            guard mark.count == 3 else { return nil }
            return SpokenAudio.Mark(start: TimeInterval(mark[0]) / 1000, range: NSRange(location: mark[1], length: mark[2]))
        }
        return SpokenAudio(audio: audio, marks: marks)
    }

    func fetchQuota() async throws -> AIQuotaStatus {
        let envelope: QuotaEnvelope = try await send("quota", method: "GET", body: Optional<EnrichBody>.none)
        return envelope.quota
    }

    // MARK: Transport

    private func send<Body: Encodable, Response: Decodable>(_ route: String, method: String, body: Body?) async throws -> Response {
        let payload = try body.map { try JSONEncoder().encode($0) }
        var (data, status) = try await perform(route, method: method, payload: payload, forceRefreshToken: false)
        if status == 401 {
            (data, status) = try await perform(route, method: method, payload: payload, forceRefreshToken: true)
        }

        guard (200..<300).contains(status) else {
            throw Self.error(status: status, data: data)
        }
        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw AIRequestError.unavailable
        }
    }

    private func perform(_ route: String, method: String, payload: Data?, forceRefreshToken: Bool) async throws -> (Data, Int) {
        let token: String
        do {
            token = try await idToken(forceRefreshToken)
        } catch {
            Logger(subsystem: "com.tangspark.echoknot", category: "AI")
                .error("No ID token: \(String(describing: error), privacy: .public)")
            throw Self.isOffline(error) ? AIRequestError.offline : AIRequestError.unauthorized
        }

        var request = URLRequest(url: baseURL.appendingPathComponent(route))
        request.httpMethod = method
        request.timeoutInterval = 60
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(timeZone(), forHTTPHeaderField: "X-Echoknot-Time-Zone")
        if let appCheck = await appCheckToken() {
            request.setValue(appCheck, forHTTPHeaderField: "X-Firebase-AppCheck")
        }
        if let proof = await entitlement() {
            request.setValue(proof.transaction, forHTTPHeaderField: "X-Echoknot-Entitlement")
            if let renewal = proof.renewal {
                request.setValue(renewal, forHTTPHeaderField: "X-Echoknot-Renewal")
            }
        }
        if let payload {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = payload
        }

        do {
            let (data, response) = try await session.data(for: request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch {
            throw Self.isOffline(error) ? AIRequestError.offline : AIRequestError.unavailable
        }
    }

    private static func isOffline(_ error: Error) -> Bool {
        let nsError = error as NSError
        guard nsError.domain == NSURLErrorDomain else { return false }
        return [NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost, NSURLErrorDataNotAllowed]
            .contains(nsError.code)
    }

    static func error(status: Int, data: Data) -> AIRequestError {
        let envelope = try? JSONDecoder().decode(ErrorEnvelope.self, from: data)
        switch (status, envelope?.error?.code) {
        case (429, "quota_exceeded"), (_, "quota_exceeded"):
            return .quotaExceeded(envelope?.quota)
        case (_, "premium_required"):
            return .premiumRequired
        case (401, _):
            return .unauthorized
        case (400, _), (413, _):
            return .invalidInput(envelope?.error?.message ?? "Echoknot couldn't use that input.")
        case (503, _), (429, _):
            return .busy
        default:
            return .unavailable
        }
    }
}
