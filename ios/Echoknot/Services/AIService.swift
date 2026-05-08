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

struct AutoFillResult: Codable, Sendable {
    let translation: String
    let sampleUsage: String
    let sampleUsageTranslation: String
    let etymology: String
    let synonyms: [String]
    let grammar: WordGrammarInfo?

    private enum CodingKeys: String, CodingKey {
        case translation
        case sampleUsage
        case sampleUsageTranslation
        case etymology
        case synonyms
        case grammar
    }

    init(
        translation: String,
        sampleUsage: String,
        sampleUsageTranslation: String,
        etymology: String,
        synonyms: [String],
        grammar: WordGrammarInfo?
    ) {
        self.translation = translation
        self.sampleUsage = sampleUsage
        self.sampleUsageTranslation = sampleUsageTranslation
        self.etymology = etymology
        self.synonyms = synonyms
        self.grammar = grammar
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        translation = try container.decodeIfPresent(String.self, forKey: .translation) ?? ""
        sampleUsage = try container.decodeIfPresent(String.self, forKey: .sampleUsage) ?? ""
        sampleUsageTranslation = try container.decodeIfPresent(String.self, forKey: .sampleUsageTranslation) ?? ""
        etymology = try container.decodeIfPresent(String.self, forKey: .etymology) ?? ""
        synonyms = try container.decodeIfPresent([String].self, forKey: .synonyms) ?? []
        grammar = try container.decodeIfPresent(WordGrammarInfo.self, forKey: .grammar)
    }
}

struct WordRefreshResult: Codable, Sendable {
    let translation: String
    let sampleUsage: String
    let sampleUsageTranslation: String
    let etymology: String
    let synonyms: [String]
    let grammar: WordGrammarInfo?
    let exampleSentence: String
    let exampleClauses: [String]

    private enum CodingKeys: String, CodingKey {
        case translation
        case sampleUsage
        case sampleUsageTranslation
        case etymology
        case synonyms
        case grammar
        case exampleSentence
        case exampleClauses
    }

    init(
        translation: String = "",
        sampleUsage: String = "",
        sampleUsageTranslation: String = "",
        etymology: String = "",
        synonyms: [String] = [],
        grammar: WordGrammarInfo? = nil,
        exampleSentence: String = "",
        exampleClauses: [String] = []
    ) {
        self.translation = translation
        self.sampleUsage = sampleUsage
        self.sampleUsageTranslation = sampleUsageTranslation
        self.etymology = etymology
        self.synonyms = synonyms
        self.grammar = grammar
        self.exampleSentence = exampleSentence
        self.exampleClauses = exampleClauses
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        translation = try container.decodeIfPresent(String.self, forKey: .translation) ?? ""
        sampleUsage = try container.decodeIfPresent(String.self, forKey: .sampleUsage) ?? ""
        sampleUsageTranslation = try container.decodeIfPresent(String.self, forKey: .sampleUsageTranslation) ?? ""
        etymology = try container.decodeIfPresent(String.self, forKey: .etymology) ?? ""
        synonyms = try container.decodeIfPresent([String].self, forKey: .synonyms) ?? []
        grammar = try container.decodeIfPresent(WordGrammarInfo.self, forKey: .grammar)
        exampleSentence = try container.decodeIfPresent(String.self, forKey: .exampleSentence) ?? ""
        exampleClauses = try container.decodeIfPresent([String].self, forKey: .exampleClauses) ?? []
    }
}

enum AIService {
    private enum Provider: String {
        case proxy
        case qwen

        var displayName: String {
            switch self {
            case .proxy:
                return "AI backend"
            case .qwen:
                return "Qwen"
            }
        }

        var defaultEndpoint: String {
            switch self {
            case .proxy:
                return ""
            case .qwen:
                // Alibaba Cloud DashScope China endpoint, OpenAI-compatible path.
                return "https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions"
            }
        }

        var defaultModel: String {
            switch self {
            case .proxy:
                return ""
            case .qwen:
                return "qwen3.5-plus"
            }
        }
    }

    private struct RuntimeConfig {
        let provider: Provider
        let endpoint: URL
        let model: String
        let apiKey: String?
        let usesProxy: Bool
    }

    private static let specializedGrammarLanguages: Set<String> = [
        "English", "French", "German", "Dutch", "Norwegian", "Swedish",
        "Italian", "Spanish", "Japanese", "Chinese", "Korean"
    ]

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
        let enable_thinking: Bool
    }

    private struct ProxyPayload: Encodable {
        let prompt: String
        let jsonMode: Bool
        let temperature: Double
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

    private static func validatedHTTPURL(_ raw: String) -> URL? {
        guard let url = URL(string: raw),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              let host = url.host,
              !host.isEmpty else {
            return nil
        }
        return url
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

    private static func configuredSecret(envKeys: [String]) -> String? {
        for key in envKeys {
            if let value = sanitizeConfiguredValue(ProcessInfo.processInfo.environment[key]) {
                return value
            }
        }
        return nil
    }

    private static func resolveProvider() -> Provider {
        if let configured = configuredValue(bundleKeys: ["AI_PROVIDER"], envKeys: ["AI_PROVIDER"])?.lowercased() {
            switch configured {
            case "qwen", "dashscope", "alibaba", "alibabacloud":
                return .qwen
            default:
                return .qwen
            }
        }

        return .qwen
    }

    private static func resolveQwenEndpoint() throws -> URL {
        if let full = configuredValue(bundleKeys: ["QWEN_CHAT_COMPLETIONS_URL"], envKeys: ["QWEN_CHAT_COMPLETIONS_URL"]) {
            guard let url = validatedHTTPURL(full) else {
                throw AIServiceError(code: .misconfigured, message: "Invalid Qwen chat completions URL.")
            }
            return url
        }

        let base = configuredValue(bundleKeys: ["QWEN_BASE_URL"], envKeys: ["QWEN_BASE_URL"]) ?? Provider.qwen.defaultEndpoint
        let trimmedBase = base.hasSuffix("/") ? String(base.dropLast()) : base
        let endpoint = trimmedBase.hasSuffix("/chat/completions") ? trimmedBase : "\(trimmedBase)/chat/completions"

        guard let url = validatedHTTPURL(endpoint) else {
            throw AIServiceError(code: .misconfigured, message: "Invalid Qwen endpoint URL.")
        }
        return url
    }

    private static func resolveEndpoint(for provider: Provider) throws -> URL {
        switch provider {
        case .proxy:
            guard let endpoint = configuredValue(bundleKeys: ["AI_PROXY_URL"], envKeys: ["AI_PROXY_URL"]),
                  let url = validatedHTTPURL(endpoint) else {
                throw AIServiceError(code: .misconfigured, message: "Missing or invalid AI_PROXY_URL.")
            }
            return url
        case .qwen:
            return try resolveQwenEndpoint()
        }
    }

    private static func resolveAPIKey(for provider: Provider) throws -> String {
        switch provider {
        case .proxy:
            return ""
        case .qwen:
            if let key = configuredSecret(envKeys: ["QWEN_API_KEY", "DASHSCOPE_API_KEY"]) {
                return key
            }
            throw AIServiceError(
                code: .misconfigured,
                message: "Missing AI_PROXY_URL. Direct Qwen credentials are only supported through process environment for local development."
            )
        }
    }

    private static func resolveModel(for provider: Provider) -> String {
        switch provider {
        case .proxy:
            return ""
        case .qwen:
            return configuredValue(
                bundleKeys: ["QWEN_MODEL"],
                envKeys: ["QWEN_MODEL"]
            ) ?? provider.defaultModel
        }
    }

    private static func resolveConfig() async throws -> RuntimeConfig {
        if configuredValue(bundleKeys: [], envKeys: ["AI_PROVIDER"]) != nil {
            let provider = resolveProvider()
            return RuntimeConfig(
                provider: provider,
                endpoint: try resolveEndpoint(for: provider),
                model: resolveModel(for: provider),
                apiKey: try resolveAPIKey(for: provider),
                usesProxy: false
            )
        }

        if configuredValue(bundleKeys: ["AI_PROXY_URL"], envKeys: ["AI_PROXY_URL"]) != nil {
            return RuntimeConfig(
                provider: .proxy,
                endpoint: try resolveEndpoint(for: .proxy),
                model: "",
                apiKey: nil,
                usesProxy: true
            )
        }

        let provider = resolveProvider()
        return RuntimeConfig(
            provider: provider,
            endpoint: try resolveEndpoint(for: provider),
            model: resolveModel(for: provider),
            apiKey: try resolveAPIKey(for: provider),
            usesProxy: false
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

        if config.usesProxy {
            request.httpBody = try JSONEncoder().encode(
                ProxyPayload(prompt: prompt, jsonMode: jsonMode, temperature: temperature)
            )
        } else {
            guard let apiKey = config.apiKey else {
                throw AIServiceError(code: .misconfigured, message: "Missing AI provider API key.")
            }
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            let payload = ChatPayload(
                model: config.model,
                messages: [ChatPayload.Message(role: "user", content: prompt)],
                temperature: temperature,
                response_format: jsonMode ? ChatPayload.JSONFormat(type: "json_object") : nil,
                enable_thinking: false
            )
            request.httpBody = try JSONEncoder().encode(payload)
        }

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
            let nsError = error as NSError
            if nsError.domain == NSURLErrorDomain {
                throw AIServiceError(
                    code: .upstream,
                    message: "Network request blocked (\(nsError.code)): \(nsError.localizedDescription). Check internet access, blockers, and whether iOS-to-\(config.provider.displayName) requests are allowed in your environment."
                )
            }
            throw toServiceError(error, providerName: config.provider.displayName)
        }
    }

    private static func callProvider(prompt: String, jsonMode: Bool = false, temperature: Double = 0.4) async throws -> String {
        let config = try await resolveConfig()
        return try await callProvider(using: config, prompt: prompt, jsonMode: jsonMode, temperature: temperature)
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

    private static func grammarOutputShapeDescription() -> String {
        "{\"partOfSpeech\":\"noun|verb|adjective|adverb|pronoun|preposition|conjunction|determiner|interjection|numeral|particle|phrase|other\",\"article\":\"\",\"headlineInfo\":\"\",\"briefHint\":\"\",\"pluralForm\":\"\",\"diminutiveForm\":\"\",\"presentForm\":\"\",\"pastForm\":\"\",\"pastParticiple\":\"\",\"comparativeForm\":\"\",\"superlativeForm\":\"\",\"paradigm\":[{\"label\":\"\",\"value\":\"\"}],\"notes\":[{\"label\":\"\",\"value\":\"\"}]}"
    }

    private static func detailTemplateGuidance(for language: String) -> String {
        switch language {
        case "English":
            return """
            English profile:
            Use grammar.headlineInfo for a compact summary such as countable noun, uncountable noun, irregular verb, or phrasal verb.
            For nouns, include plural only when useful.
            For verbs, prefer 3-5 forms labeled base, 3rd singular, past, past participle, gerund when those forms help review.
            For adjectives, include comparative and superlative when useful or irregular.
            Use grammar.notes for short usage points such as preposition pattern, transitive/intransitive, or register.
            """
        case "Dutch":
            return """
            Dutch profile:
            For nouns, include article de or het when known and use grammar.headlineInfo such as de noun or het noun.
            For nouns, prefer forms labeled singular, plural, diminutive. Also fill article, pluralForm, and diminutiveForm when known.
            For verbs, prefer infinitive, present singular, past, past participle. Also fill presentForm, pastForm, and pastParticiple when known.
            Use grammar.notes for separable verbs, fixed prepositions, or register.
            """
        case "German":
            return """
            German profile:
            For nouns, include article der, die, or das when known and give plural when useful.
            For verbs, prefer infinitive, 3rd singular present, Prateritum, Partizip II.
            For adjectives, include comparative and superlative only when useful.
            Use grammar.headlineInfo for compact learner cues such as masculine noun or irregular verb.
            Use grammar.notes for case-governing prepositions, separable prefixes, or strong/weak notes only when important.
            """
        case "French":
            return """
            French profile:
            For nouns, include article le, la, or l' when known and note masculine or feminine in grammar.headlineInfo.
            For verbs, prefer infinitive, present il/elle form, past participle, and one commonly reviewed past form if useful.
            For adjectives, include feminine and plural or comparative only when useful.
            Use grammar.notes for liaison-sensitive spelling, fixed prepositions, or register only when important.
            """
        case "Spanish":
            return """
            Spanish profile:
            For nouns, include article el or la when known and include plural when useful.
            For verbs, prefer infinitive, present 3rd singular, preterite 3rd singular, past participle.
            For adjectives, include feminine and plural or comparative only when useful.
            Use grammar.headlineInfo for compact cues such as masculine noun or irregular verb.
            Use grammar.notes for ser/estar, reflexive use, or fixed prepositions only when needed.
            """
        case "Italian":
            return """
            Italian profile:
            For nouns, include article when known and include plural when useful.
            For verbs, prefer infinitive, present 3rd singular, past participle, and one common past form if useful.
            For adjectives, include feminine or plural forms only when useful.
            Use grammar.notes for preposition patterns or register only when important.
            """
        case "Norwegian", "Swedish":
            return """
            Scandinavian profile:
            Use grammar.headlineInfo for concise learner cues such as common gender noun, neuter noun, or irregular verb.
            For nouns, include useful number or definiteness contrasts when they help review.
            For verbs, prefer infinitive, present, past, and participle or supine when useful.
            Use grammar.notes for fixed prepositions, definite forms, or register only when important.
            """
        case "Japanese":
            return """
            Japanese profile:
            Do not force a European-style paradigm onto every word.
            Use grammar.headlineInfo for a short cue such as ichidan verb, godan verb, i-adjective, na-adjective, or common noun.
            For verbs and adjectives, use grammar.paradigm for 3-5 practical forms such as dictionary, polite, te-form, past, negative when useful.
            Use grammar.notes for kana reading, pitch/register, transitivity, or common particle pattern when helpful.
            """
        case "Chinese":
            return """
            Chinese profile:
            Do not invent European-style conjugation.
            Keep grammar.paradigm empty unless a labeled written-form contrast is genuinely useful.
            Use grammar.headlineInfo for a compact cue such as measure-word noun, verb-object phrase, or set expression.
            Use grammar.notes with learner-facing labels such as Simplified, Traditional, Pinyin, Zhuyin, Classifier, Pattern, Register, or Aspect when known.
            Always include both Simplified and Traditional forms when useful, and include both Pinyin and Zhuyin.
            Put any broad learner explanation into grammar.briefHint as one short sentence.
            """
        case "Korean":
            return """
            Korean profile:
            Do not force a full European-style conjugation table for every word.
            Use grammar.headlineInfo for compact cues such as dictionary verb, adjective, noun, or set phrase.
            For verbs and adjectives, use grammar.paradigm for practical forms such as dictionary, polite present, past, or connective form when useful.
            Use grammar.notes for romanization, honorific/register, or particle pattern when helpful.
            """
        default:
            return """
            This language does not have a specialized grammar profile in the app yet.
            Keep grammar very light.
            If confident, set partOfSpeech and grammar.headlineInfo.
            Prefer grammar.briefHint as one short learner-friendly sentence.
            Only use grammar.paradigm or grammar.notes when there is one especially useful detail.
            """
        }
    }

    private static func briefHintGuidance(in learnerTranslationLanguage: String) -> String {
        "grammar.briefHint must read like a language tutor coaching a student on usage in \(learnerTranslationLanguage): use a few words or at most one short sentence, focus on how or when the word is used, not a dictionary definition."
    }

    static func autoFillWord(
        word: String,
        targetLanguage: String,
        learnerLocale: AppLocale,
        proficiencyLevel: AppProficiencyLevel
    ) async throws -> AutoFillResult {
        let learnerTranslationLanguage = learnerTranslationPromptLabel(for: learnerLocale)
        let guidance = autoFillSentenceGuidance(for: proficiencyLevel)
        let detailGuidance = detailTemplateGuidance(for: targetLanguage)

        do {
            let text = try await callProvider(
                prompt: "The learner studies \(targetLanguage) and wants explanations in \(learnerTranslationLanguage). Return valid JSON only.\n" +
                "\(guidance)\n" +
                "\(detailGuidance)\n" +
                "Word: \"\(word)\"\n" +
                "Tasks:\n" +
                "1) Provide the best \(learnerTranslationLanguage) translation for this word.\n" +
                "2) Write a natural sentence in \(targetLanguage) that a native speaker would actually say using this word.\n" +
                "3) Translate that sentence into \(learnerTranslationLanguage).\n" +
                "4) Give concise etymology (or 'Unknown').\n" +
                "5) Give up to 6 close synonyms in the target language.\n" +
                "6) Fill grammar using the specialized language profile when available. Write grammar.headlineInfo and grammar.briefHint in \(learnerTranslationLanguage). Use short labels in \(learnerTranslationLanguage) for grammar.paradigm and grammar.notes.\n" +
                "6a) \(briefHintGuidance(in: learnerTranslationLanguage))\n" +
                "7) If \(targetLanguage) is not one of the specialized grammar languages, keep grammar brief and rely on grammar.briefHint instead of a large form table.\n" +
                "Output shape: {\"translation\":\"\",\"sampleUsage\":\"\",\"sampleUsageTranslation\":\"\",\"etymology\":\"\",\"synonyms\":[],\"grammar\":\(grammarOutputShapeDescription())}",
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
                prompt: "Provide linguistic context for \"\(word)\" in \(language). Return JSON only.\n" +
                "\(detailTemplateGuidance(for: language))\n" +
                "Give one natural example sentence, 2-4 short example clauses or collocations, concise etymology, up to 6 synonyms, and grammar.\n" +
                "Write grammar.headlineInfo and grammar.briefHint in concise learner-facing wording. Use short labels for grammar.paradigm and grammar.notes.\n" +
                "\(briefHintGuidance(in: "the learner's explanation language"))\n" +
                "Grammar shape: \(grammarOutputShapeDescription()). " +
                "Output shape: {\"exampleSentence\":\"\",\"exampleClauses\":[],\"etymology\":\"\",\"synonyms\":[],\"grammar\":{...}}. " +
                "Leave irrelevant string fields empty.",
                jsonMode: true
            )
            let json = try extractJSONObject(text)
            return try JSONDecoder().decode(WordEntry.AIExpansion.self, from: Data(json.utf8))
        } catch {
            throw toServiceError(error, providerName: "AI provider")
        }
    }

    static func refreshWordDetails(
        word: String,
        language: String,
        learnerLocale: AppLocale,
        proficiencyLevel: AppProficiencyLevel
    ) async throws -> WordRefreshResult {
        let learnerTranslationLanguage = learnerTranslationPromptLabel(for: learnerLocale)
        let guidance = autoFillSentenceGuidance(for: proficiencyLevel)
        let detailGuidance = detailTemplateGuidance(for: language)

        do {
            let text = try await callProvider(
                prompt: "The learner studies \(language) and wants explanations in \(learnerTranslationLanguage). Return valid JSON only.\n" +
                "\(guidance)\n" +
                "\(detailGuidance)\n" +
                "Word: \"\(word)\"\n" +
                "Tasks:\n" +
                "1) Give the best \(learnerTranslationLanguage) translation.\n" +
                "2) Write one natural example sentence in \(language) using the word.\n" +
                "3) Translate that sentence into \(learnerTranslationLanguage).\n" +
                "4) Provide 2-4 short example clauses or collocations in \(language).\n" +
                "5) Give concise etymology (or 'Unknown').\n" +
                "6) Give up to 6 close synonyms in \(language).\n" +
                "7) Fill grammar using the specialized language profile when available. Write grammar.headlineInfo and grammar.briefHint in \(learnerTranslationLanguage). Use short labels in \(learnerTranslationLanguage) for grammar.paradigm and grammar.notes.\n" +
                "7a) \(briefHintGuidance(in: learnerTranslationLanguage))\n" +
                "8) If \(language) is not one of the specialized grammar languages, keep grammar very brief and prefer grammar.briefHint.\n" +
                "Output shape: {\"translation\":\"\",\"sampleUsage\":\"\",\"sampleUsageTranslation\":\"\",\"exampleSentence\":\"\",\"exampleClauses\":[],\"etymology\":\"\",\"synonyms\":[],\"grammar\":\(grammarOutputShapeDescription())}",
                jsonMode: true
            )
            let json = try extractJSONObject(text)
            return try JSONDecoder().decode(WordRefreshResult.self, from: Data(json.utf8))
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

    static func fetchDailyQuote(language: String, translationLanguage: String) async throws -> DailyQuote {
        do {
            let text = try await callProvider(
                prompt: "Return a single JSON object with one famous, inspiring quote in \(language). " +
                "Choose a widely known quote from literature, philosophy, science, or history. " +
                "The quote text must be in \(language). " +
                "Output shape: {\"quote\":\"\",\"attribution\":\"\",\"translation\":\"\"} " +
                "where translation is a natural \(translationLanguage) rendering of the quote. " +
                "Return JSON only, no extra text.",
                jsonMode: true,
                temperature: 0.7
            )
            let json = try extractJSONObject(text)
            return try JSONDecoder().decode(DailyQuote.self, from: Data(json.utf8))
        } catch {
            throw toServiceError(error, providerName: "AI provider")
        }
    }
}
