import FirebaseAppCheck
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
}

/// Everything the server knows about a word. `sampleUsage` doubles as the example sentence.
struct EnrichResult: Codable, Equatable, Sendable {
    let translation: String
    let sampleUsage: String
    let sampleUsageTranslation: String
    let exampleClauses: [String]
    let etymology: String
    let synonyms: [String]
    let grammar: WordGrammarInfo?

    init(
        translation: String,
        sampleUsage: String = "",
        sampleUsageTranslation: String = "",
        exampleClauses: [String] = [],
        etymology: String = "",
        synonyms: [String] = [],
        grammar: WordGrammarInfo? = nil
    ) {
        self.translation = translation
        self.sampleUsage = sampleUsage
        self.sampleUsageTranslation = sampleUsageTranslation
        self.exampleClauses = exampleClauses
        self.etymology = etymology
        self.synonyms = synonyms
        self.grammar = grammar
    }

    private enum CodingKeys: String, CodingKey {
        case translation, sampleUsage, sampleUsageTranslation, exampleClauses, etymology, synonyms, grammar
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        translation = try c.decodeIfPresent(String.self, forKey: .translation) ?? ""
        sampleUsage = try c.decodeIfPresent(String.self, forKey: .sampleUsage) ?? ""
        sampleUsageTranslation = try c.decodeIfPresent(String.self, forKey: .sampleUsageTranslation) ?? ""
        exampleClauses = try c.decodeIfPresent([String].self, forKey: .exampleClauses) ?? []
        etymology = try c.decodeIfPresent(String.self, forKey: .etymology) ?? ""
        synonyms = try c.decodeIfPresent([String].self, forKey: .synonyms) ?? []
        grammar = try c.decodeIfPresent(WordGrammarInfo.self, forKey: .grammar)
    }

    /// The details a knot keeps beyond its main fields.
    var expansion: WordEntry.AIExpansion {
        let trimmedEtymology = etymology.trimmingCharacters(in: .whitespacesAndNewlines)
        return WordEntry.AIExpansion(
            exampleSentence: sampleUsage,
            etymology: trimmedEtymology.isEmpty ? nil : trimmedEtymology,
            synonyms: synonyms,
            grammar: grammar,
            exampleClauses: exampleClauses
        )
    }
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

    var errorDescription: String? {
        switch self {
        case .quotaExceeded:
            return "You've used today's AI for this. It resets at midnight."
        case .busy:
            return "AI is busy right now. Try again in a minute."
        case .unauthorized:
            return "Echoknot couldn't confirm this device. Try again, or update the app."
        case let .invalidInput(message):
            return message
        case .unavailable:
            return "AI is unavailable right now. Try again later."
        case .offline:
            return "You're offline. Connect to the internet and try again."
        }
    }
}

/// The AI operations the app uses. Closures so tests can replace any of them.
struct AIGateway: Sendable {
    let enrich: @Sendable (_ word: String, _ language: String, _ locale: AppLocale, _ level: AppProficiencyLevel) async throws -> (EnrichResult, AIQuotaStatus?)
    let generateEcho: @Sendable (_ words: [String], _ language: String, _ locale: AppLocale, _ level: AppProficiencyLevel, _ sentences: Int) async throws -> (EchoResult, AIQuotaStatus?)
    let fetchQuota: @Sendable () async throws -> AIQuotaStatus

    static let live: AIGateway = {
        let client = EchoknotAPIClient.live
        return AIGateway(
            enrich: { word, language, locale, level in
                try await client.enrich(word: word, language: language, locale: locale, level: level)
            },
            generateEcho: { words, language, locale, level, sentences in
                try await client.generateEcho(words: words, language: language, locale: locale, level: level, sentences: sentences)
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
    /// The StoreKit 2 signed transaction for an active Premium subscription, if any.
    let entitlement: @Sendable () async -> String?
    let timeZone: @Sendable () -> String

    static let live = EchoknotAPIClient(
        baseURL: ProcessInfo.processInfo.environment["ECHOKNOT_API_BASE_URL"].flatMap(URL.init(string:)) ?? defaultBaseURL,
        session: .shared,
        idToken: { forceRefresh in try await FirebaseAuthService.shared.idToken(forceRefresh: forceRefresh) },
        appCheckToken: liveAppCheckToken,
        entitlement: { await PremiumEntitlementService.shared.currentEntitlementJWS() },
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
    }

    private struct EchoBody: Encodable {
        let words: [String]
        let language: String
        let learnerLocale: String
        let level: String
        let sentences: Int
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

    func enrich(word: String, language: String, locale: AppLocale, level: AppProficiencyLevel) async throws -> (EnrichResult, AIQuotaStatus?) {
        let body = EnrichBody(word: word, language: language, learnerLocale: locale.rawValue, level: level.rawValue)
        let envelope: ResultEnvelope<EnrichResult> = try await send("enrich", method: "POST", body: body)
        return (envelope.result, envelope.quota)
    }

    func generateEcho(words: [String], language: String, locale: AppLocale, level: AppProficiencyLevel, sentences: Int) async throws -> (EchoResult, AIQuotaStatus?) {
        let body = EchoBody(words: words, language: language, learnerLocale: locale.rawValue, level: level.rawValue, sentences: sentences)
        let envelope: ResultEnvelope<EchoResult> = try await send("echo", method: "POST", body: body)
        return (envelope.result, envelope.quota)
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
        if let jws = await entitlement() {
            request.setValue(jws, forHTTPHeaderField: "X-Echoknot-Entitlement")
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
