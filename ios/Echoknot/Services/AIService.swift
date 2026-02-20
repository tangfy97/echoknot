import Foundation

enum AIErrorCode {
    case quotaExceeded
    case misconfigured
    case upstream
}

struct AIServiceError: LocalizedError {
    let code: AIErrorCode
    let message: String

    var errorDescription: String? { message }
}

struct AutoFillResult: Codable {
    let translation: String
    let sampleUsage: String
    let sampleUsageTranslation: String
    let etymology: String
    let synonyms: [String]
}

enum AIService {
    private actor IPRegionCache {
        private var cached: (countryCode: String, savedAt: Date)?

        func loadIfFresh(maxAge: TimeInterval) -> String? {
            guard let cached else { return nil }
            guard Date().timeIntervalSince(cached.savedAt) <= maxAge else { return nil }
            return cached.countryCode
        }

        func save(countryCode: String) {
            cached = (countryCode, Date())
        }
    }

    private enum Provider: String {
        case groq
        case qwen

        var displayName: String {
            switch self {
            case .groq:
                return "Groq"
            case .qwen:
                return "Qwen"
            }
        }

        var defaultEndpoint: String {
            switch self {
            case .groq:
                return "https://api.groq.com/openai/v1/chat/completions"
            case .qwen:
                // Alibaba Cloud DashScope China endpoint, OpenAI-compatible path.
                return "https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions"
            }
        }

        var defaultModel: String {
            switch self {
            case .groq:
                return "llama-3.1-8b-instant"
            case .qwen:
                return "qwen3.5-plus"
            }
        }
    }

    private enum QwenRegion {
        case china
        case international

        var defaultBaseURL: String {
            switch self {
            case .china:
                return "https://dashscope.aliyuncs.com/compatible-mode/v1"
            case .international:
                // Singapore endpoint for global traffic.
                return "https://dashscope-intl.aliyuncs.com/compatible-mode/v1"
            }
        }
    }

    private struct RuntimeConfig {
        let provider: Provider
        let endpoint: URL
        let model: String
        let apiKey: String
    }

    private static let ipRegionCache = IPRegionCache()
    private static let ipRegionCacheTTL: TimeInterval = 15 * 60

    private struct OpenAICompatibleResponse: Decodable {
        struct ServiceError: Decodable {
            let message: String?
            let type: String?
            let code: String?
        }

        struct Choice: Decodable {
            struct Message: Decodable {
                let content: String?
            }
            let message: Message?
        }

        let error: ServiceError?
        let choices: [Choice]?
    }

    private struct ChatPayload: Encodable {
        struct Message: Encodable {
            let role: String
            let content: String
        }

        struct JSONFormat: Encodable {
            let type: String
        }

        let model: String
        let messages: [Message]
        let temperature: Double
        let response_format: JSONFormat?
    }

    private static func sanitizeConfiguredValue(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Xcode may leave unresolved build settings in Info.plist like "$(QWEN_API_KEY)".
        if trimmed.hasPrefix("$("), trimmed.hasSuffix(")") {
            return nil
        }

        return trimmed
    }

    private static func configuredValue(bundleKeys: [String], envKeys: [String] = []) -> String? {
        for key in envKeys {
            if let value = sanitizeConfiguredValue(ProcessInfo.processInfo.environment[key]) {
                return value
            }
        }

        for key in bundleKeys {
            if let value = sanitizeConfiguredValue(Bundle.main.object(forInfoDictionaryKey: key) as? String) {
                return value
            }
        }

        return nil
    }

    private static func countryCodeOverride() -> String? {
        configuredValue(
            bundleKeys: ["AI_IP_COUNTRY_CODE_OVERRIDE"],
            envKeys: ["AI_IP_COUNTRY_CODE_OVERRIDE"]
        )?.uppercased()
    }

    private static func detectCountryCodeFromCloudflareTrace(_ body: String) -> String? {
        let lines = body.split(separator: "\n")
        for line in lines {
            guard line.hasPrefix("loc=") else { continue }
            let value = line.replacingOccurrences(of: "loc=", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
            if value.count == 2 {
                return value.uppercased()
            }
        }
        return nil
    }

    private static func fetchCountryCode(url: URL, timeout: TimeInterval = 2.5) async -> String? {
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("text/plain", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return nil
            }

            let body = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !body.isEmpty else { return nil }

            if url.absoluteString.contains("cdn-cgi/trace") {
                return detectCountryCodeFromCloudflareTrace(body)
            }

            let compact = body.replacingOccurrences(of: "\n", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
            if compact.count == 2 {
                return compact.uppercased()
            }
            return nil
        } catch {
            return nil
        }
    }

    private static func currentIPCountryCode() async -> String? {
        if let override = countryCodeOverride() {
            return override
        }

        if let cached = await ipRegionCache.loadIfFresh(maxAge: ipRegionCacheTTL) {
            return cached
        }

        let probes = [
            URL(string: "https://www.cloudflare.com/cdn-cgi/trace"),
            URL(string: "https://ifconfig.co/country-iso")
        ].compactMap { $0 }

        for probe in probes {
            if let code = await fetchCountryCode(url: probe) {
                await ipRegionCache.save(countryCode: code)
                return code
            }
        }

        return nil
    }

    private static func isIPInChina() async -> Bool {
        (await currentIPCountryCode()) == "CN"
    }

    private static func hasQwenCredentialConfigured() -> Bool {
        configuredValue(bundleKeys: ["QWEN_API_KEY"], envKeys: ["QWEN_API_KEY", "DASHSCOPE_API_KEY"]) != nil
    }

    private static func resolveProvider() async -> Provider {
        if let configured = configuredValue(bundleKeys: ["AI_PROVIDER"], envKeys: ["AI_PROVIDER"])?.lowercased() {
            switch configured {
            case "qwen", "dashscope", "alibaba", "alibabacloud":
                return await isIPInChina() ? .qwen : .groq
            case "groq":
                return .groq
            case "auto":
                if await isIPInChina(), hasQwenCredentialConfigured() {
                    return .qwen
                }
                return .groq
            default:
                return .groq
            }
        }

        // Optional auto-detect for China deployments if only Qwen credentials are supplied.
        if hasQwenCredentialConfigured(),
           configuredValue(bundleKeys: ["GROQ_API_KEY", "VITE_GROQ_API_KEY"], envKeys: ["GROQ_API_KEY"]) == nil {
            return await isIPInChina() ? .qwen : .groq
        }

        return .groq
    }

    private static func resolveQwenEndpoint(region: QwenRegion) throws -> URL {
        if region == .china,
           let full = configuredValue(bundleKeys: ["QWEN_CHAT_COMPLETIONS_URL"], envKeys: ["QWEN_CHAT_COMPLETIONS_URL"]) {
            guard let url = URL(string: full) else {
                throw AIServiceError(code: .misconfigured, message: "Invalid Qwen chat completions URL.")
            }
            return url
        }

        let base: String
        if region == .china {
            base = configuredValue(bundleKeys: ["QWEN_BASE_URL"], envKeys: ["QWEN_BASE_URL"]) ?? region.defaultBaseURL
        } else {
            base = region.defaultBaseURL
        }

        let trimmedBase = base.hasSuffix("/") ? String(base.dropLast()) : base
        let endpoint = trimmedBase.hasSuffix("/chat/completions") ? trimmedBase : "\(trimmedBase)/chat/completions"

        guard let url = URL(string: endpoint) else {
            throw AIServiceError(code: .misconfigured, message: "Invalid Qwen endpoint URL.")
        }
        return url
    }

    private static func resolveEndpoint(for provider: Provider) throws -> URL {
        switch provider {
        case .groq:
            let endpoint = configuredValue(
                bundleKeys: ["GROQ_CHAT_COMPLETIONS_URL"],
                envKeys: ["GROQ_CHAT_COMPLETIONS_URL"]
            ) ?? provider.defaultEndpoint
            guard let url = URL(string: endpoint) else {
                throw AIServiceError(code: .misconfigured, message: "Invalid Groq endpoint URL.")
            }
            return url
        case .qwen:
            return try resolveQwenEndpoint(region: .china)
        }
    }

    private static func resolveAPIKey(for provider: Provider) throws -> String {
        switch provider {
        case .groq:
            if let key = configuredValue(
                bundleKeys: ["GROQ_API_KEY", "VITE_GROQ_API_KEY"],
                envKeys: ["GROQ_API_KEY"]
            ) {
                return key
            }
            throw AIServiceError(
                code: .misconfigured,
                message: "Missing GROQ_API_KEY. AI features are unavailable until it is configured."
            )
        case .qwen:
            if let key = configuredValue(
                bundleKeys: ["QWEN_API_KEY"],
                envKeys: ["QWEN_API_KEY", "DASHSCOPE_API_KEY"]
            ) {
                return key
            }
            throw AIServiceError(
                code: .misconfigured,
                message: "Missing QWEN_API_KEY (or DASHSCOPE_API_KEY). AI features are unavailable until it is configured."
            )
        }
    }

    private static func resolveModel(for provider: Provider) -> String {
        switch provider {
        case .groq:
            return configuredValue(
                bundleKeys: ["GROQ_MODEL", "VITE_GROQ_MODEL"],
                envKeys: ["GROQ_MODEL"]
            ) ?? provider.defaultModel
        case .qwen:
            return configuredValue(
                bundleKeys: ["QWEN_MODEL"],
                envKeys: ["QWEN_MODEL"]
            ) ?? provider.defaultModel
        }
    }

    private static func resolveConfig() async throws -> RuntimeConfig {
        let provider = await resolveProvider()
        return RuntimeConfig(
            provider: provider,
            endpoint: try resolveEndpoint(for: provider),
            model: resolveModel(for: provider),
            apiKey: try resolveAPIKey(for: provider)
        )
    }

    private static func resolveQwenInternationalFallbackConfig() throws -> RuntimeConfig {
        RuntimeConfig(
            provider: .qwen,
            endpoint: try resolveQwenEndpoint(region: .international),
            model: resolveModel(for: .qwen),
            apiKey: try resolveAPIKey(for: .qwen)
        )
    }

    private static func extractJSONObject(_ text: String) throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("{") && trimmed.hasSuffix("}") {
            return trimmed
        }

        guard let start = trimmed.firstIndex(of: "{"),
              let end = trimmed.lastIndex(of: "}"),
              start < end else {
            throw AIServiceError(code: .upstream, message: "Model did not return valid JSON.")
        }
        return String(trimmed[start...end])
    }

    private static func callProvider(using config: RuntimeConfig, prompt: String, jsonMode: Bool, temperature: Double) async throws -> String {
        var request = URLRequest(url: config.endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")

        let payload = ChatPayload(
            model: config.model,
            messages: [ChatPayload.Message(role: "user", content: prompt)],
            temperature: temperature,
            response_format: jsonMode ? ChatPayload.JSONFormat(type: "json_object") : nil
        )

        request.httpBody = try JSONEncoder().encode(payload)

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let decoded = try? JSONDecoder().decode(OpenAICompatibleResponse.self, from: data)

            if status < 200 || status >= 300 || decoded?.error != nil {
                let errMessage = decoded?.error?.message ?? "\(config.provider.displayName) request failed (\(status))."
                let errType = decoded?.error?.type.map { "\($0) " } ?? ""
                throw AIServiceError(code: .upstream, message: "\(errType)\(errMessage)".trimmingCharacters(in: .whitespaces))
            }

            let text = decoded?.choices?.first?.message?.content?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !text.isEmpty else {
                throw AIServiceError(code: .upstream, message: "\(config.provider.displayName) returned an empty response.")
            }
            return text
        } catch let error as AIServiceError {
            throw toServiceError(error, providerName: config.provider.displayName)
        } catch {
            if (error as NSError).domain == NSURLErrorDomain {
                throw AIServiceError(
                    code: .upstream,
                    message: "Network request blocked. Check internet access, blockers, and whether iOS-to-\(config.provider.displayName) requests are allowed in your environment."
                )
            }
            throw toServiceError(error, providerName: config.provider.displayName)
        }
    }

    private static func shouldAttemptQwenInternationalFallback(_ error: AIServiceError) -> Bool {
        if error.code == .quotaExceeded {
            return true
        }

        guard error.code == .upstream else {
            return false
        }

        let normalized = error.message.lowercased()
        return normalized.contains("empty response") ||
            normalized.contains("network request blocked") ||
            normalized.contains("timed out") ||
            normalized.contains("timeout") ||
            normalized.contains("service unavailable") ||
            normalized.contains("temporarily unavailable") ||
            normalized.contains("request failed (5")
    }

    private static func callProvider(prompt: String, jsonMode: Bool = false, temperature: Double = 0.4) async throws -> String {
        let config = try await resolveConfig()

        do {
            return try await callProvider(using: config, prompt: prompt, jsonMode: jsonMode, temperature: temperature)
        } catch let primaryError as AIServiceError {
            guard config.provider == .groq else {
                throw primaryError
            }

            // Outside China, when Groq quota/no-response errors occur, fall back to Qwen's international endpoint.
            let countryCode = await currentIPCountryCode()
            guard countryCode != "CN",
                  hasQwenCredentialConfigured(),
                  shouldAttemptQwenInternationalFallback(primaryError) else {
                throw primaryError
            }

            do {
                let qwenFallback = try resolveQwenInternationalFallbackConfig()
                return try await callProvider(using: qwenFallback, prompt: prompt, jsonMode: jsonMode, temperature: temperature)
            } catch let fallbackError as AIServiceError {
                throw AIServiceError(
                    code: fallbackError.code,
                    message: "Groq unavailable and Qwen fallback failed. \(fallbackError.message)"
                )
            } catch {
                throw AIServiceError(
                    code: .upstream,
                    message: "Groq unavailable and Qwen fallback failed. \(error.localizedDescription)"
                )
            }
        }
    }

    private static func toServiceError(_ error: Error, providerName: String) -> AIServiceError {
        if let serviceError = error as? AIServiceError {
            let normalized = serviceError.message.lowercased()
            if normalized.contains("rate limit") || normalized.contains("quota") || normalized.contains("too many requests") || normalized.contains("429") {
                return AIServiceError(
                    code: .quotaExceeded,
                    message: "\(providerName) rate/quota limit reached. AI actions are temporarily disabled. Wait for reset or adjust your plan."
                )
            }
            return serviceError
        }

        let message = error.localizedDescription
        let normalized = message.lowercased()
        if normalized.contains("rate limit") || normalized.contains("quota") || normalized.contains("too many requests") || normalized.contains("429") {
            return AIServiceError(
                code: .quotaExceeded,
                message: "\(providerName) rate/quota limit reached. AI actions are temporarily disabled. Wait for reset or adjust your plan."
            )
        }
        return AIServiceError(code: .upstream, message: message)
    }

    static func isQuotaExceededError(_ error: Error) -> Bool {
        guard let serviceError = error as? AIServiceError else { return false }
        return serviceError.code == .quotaExceeded
    }

    private static func learnerTranslationPromptLabel(for locale: AppLocale) -> String {
        UIHelpers.learnerTranslationLanguagePromptLabel(for: locale)
    }

    private static func autoFillSentenceGuidance(for proficiencyLevel: AppProficiencyLevel) -> String {
        switch proficiencyLevel {
        case .beginnerA2:
            return "Level: CEFR A2 (Beginner). Use short and clear everyday language. Keep sample sentence around 6-12 words. Avoid idioms and rare vocabulary."
        case .intermediateB1B2:
            return "Level: CEFR B1-B2 (Intermediate). Use natural daily language with moderate complexity. Keep sample sentence around 10-18 words. One subordinate clause is allowed."
        case .advancedC1:
            return "Level: CEFR C1 (Advanced). Use nuanced, natural language with richer vocabulary. Keep sample sentence around 15-28 words. Idiomatic phrasing is allowed when natural."
        }
    }

    private static func storyGuidance(for proficiencyLevel: AppProficiencyLevel, sentenceLimit: Int) -> String {
        let normalizedSentenceLimit = max(5, min(10, sentenceLimit))
        let sentenceConstraint = "Hard constraint: the story body must use at most \(normalizedSentenceLimit) sentences."

        switch proficiencyLevel {
        case .beginnerA2:
            let minWords = normalizedSentenceLimit * 8
            let maxWords = normalizedSentenceLimit * 12
            return "Write at CEFR A2 (Beginner): simple grammar, concrete words, short sentences, no uncommon idioms, target \(minWords)-\(maxWords) words. \(sentenceConstraint)"
        case .intermediateB1B2:
            let minWords = normalizedSentenceLimit * 10
            let maxWords = normalizedSentenceLimit * 16
            return "Write at CEFR B1-B2 (Intermediate): mostly common vocabulary with some varied structures, target \(minWords)-\(maxWords) words. \(sentenceConstraint)"
        case .advancedC1:
            let minWords = normalizedSentenceLimit * 12
            let maxWords = normalizedSentenceLimit * 20
            return "Write at CEFR C1 (Advanced): fluent style, nuanced expressions, complex structures where natural, target \(minWords)-\(maxWords) words. \(sentenceConstraint)"
        }
    }

    static func autoFillWord(
        word: String,
        targetLanguage: String,
        learnerLocale: AppLocale,
        proficiencyLevel: AppProficiencyLevel
    ) async throws -> AutoFillResult {
        let learnerTranslationLanguage = learnerTranslationPromptLabel(for: learnerLocale)
        let guidance = autoFillSentenceGuidance(for: proficiencyLevel)

        do {
            let text = try await callProvider(
                prompt: "The learner studies \(targetLanguage) and wants explanations in \(learnerTranslationLanguage). Return valid JSON only.\n" +
                "\(guidance)\n" +
                "Word: \"\(word)\"\n" +
                "Tasks:\n" +
                "1) Provide the best \(learnerTranslationLanguage) translation for this word.\n" +
                "2) Write a natural sentence in \(targetLanguage) that a native speaker would actually say using this word.\n" +
                "3) Translate that sentence into \(learnerTranslationLanguage).\n" +
                "4) Give concise etymology (or 'Unknown').\n" +
                "5) Give up to 6 close synonyms in the target language.\n" +
                "Output shape: {\"translation\":\"\",\"sampleUsage\":\"\",\"sampleUsageTranslation\":\"\",\"etymology\":\"\",\"synonyms\":[]}",
                jsonMode: true
            )
            let json = try extractJSONObject(text)
            return try JSONDecoder().decode(AutoFillResult.self, from: Data(json.utf8))
        } catch {
            throw toServiceError(error, providerName: "AI provider")
        }
    }

    static func expandWord(word: String, language: String) async throws -> WordEntry.AIExpansion {
        do {
            let text = try await callProvider(
                prompt: "Provide linguistic context for \"\(word)\" in \(language). Return JSON only with keys: exampleSentence, etymology, synonyms.",
                jsonMode: true
            )
            let json = try extractJSONObject(text)
            return try JSONDecoder().decode(WordEntry.AIExpansion.self, from: Data(json.utf8))
        } catch {
            throw toServiceError(error, providerName: "AI provider")
        }
    }

    static func generateEchoStory(
        words: [WordEntry],
        targetLanguage: String,
        learnerLocale: AppLocale,
        proficiencyLevel: AppProficiencyLevel,
        sentenceLimit: Int
    ) async throws -> String {
        let learnerTranslationLanguage = learnerTranslationPromptLabel(for: learnerLocale)
        let normalizedSentenceLimit = max(5, min(10, sentenceLimit))
        let guidance = storyGuidance(for: proficiencyLevel, sentenceLimit: normalizedSentenceLimit)

        do {
            let wordList = words.map(\.word).joined(separator: ", ")
            return try await callProvider(
                prompt: "Write a short, natural story in \(targetLanguage) using these words naturally: \(wordList).\n" +
                "\(guidance)\n" +
                "Use no more than \(normalizedSentenceLimit) sentences in the story body.\n" +
                "After the story, add a \(learnerTranslationLanguage) translation under a heading 'Translation:'.",
                temperature: 0.6
            )
        } catch {
            throw toServiceError(error, providerName: "AI provider")
        }
    }
}
