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
    private struct GroqResponse: Decodable {
        struct GroqError: Decodable {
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

        let error: GroqError?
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

    private static func getAPIKey() throws -> String {
        let fromBundle = (Bundle.main.object(forInfoDictionaryKey: "GROQ_API_KEY") as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let fromLegacyBundle = (Bundle.main.object(forInfoDictionaryKey: "VITE_GROQ_API_KEY") as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let fromEnv = ProcessInfo.processInfo.environment["GROQ_API_KEY"]?.trimmingCharacters(in: .whitespacesAndNewlines)

        let key = fromBundle ?? fromLegacyBundle ?? fromEnv
        guard let key, !key.isEmpty else {
            throw AIServiceError(
                code: .misconfigured,
                message: "Missing GROQ_API_KEY. AI features are unavailable until it is configured."
            )
        }
        return key
    }

    private static func model() -> String {
        let fromBundle = (Bundle.main.object(forInfoDictionaryKey: "GROQ_MODEL") as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let fromLegacyBundle = (Bundle.main.object(forInfoDictionaryKey: "VITE_GROQ_MODEL") as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let fromEnv = ProcessInfo.processInfo.environment["GROQ_MODEL"]?.trimmingCharacters(in: .whitespacesAndNewlines)
        return fromBundle?.isEmpty == false ? fromBundle! : (fromLegacyBundle?.isEmpty == false ? fromLegacyBundle! : (fromEnv?.isEmpty == false ? fromEnv! : "llama-3.1-8b-instant"))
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

    private static func callGroq(prompt: String, jsonMode: Bool = false, temperature: Double = 0.4) async throws -> String {
        let key = try getAPIKey()
        guard let url = URL(string: "https://api.groq.com/openai/v1/chat/completions") else {
            throw AIServiceError(code: .upstream, message: "Invalid Groq endpoint URL.")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")

        let payload = ChatPayload(
            model: model(),
            messages: [ChatPayload.Message(role: "user", content: prompt)],
            temperature: temperature,
            response_format: jsonMode ? ChatPayload.JSONFormat(type: "json_object") : nil
        )

        request.httpBody = try JSONEncoder().encode(payload)

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let decoded = try? JSONDecoder().decode(GroqResponse.self, from: data)

            if status < 200 || status >= 300 || decoded?.error != nil {
                let errMessage = decoded?.error?.message ?? "Groq request failed (\(status))."
                let errType = decoded?.error?.type.map { "\($0) " } ?? ""
                throw AIServiceError(code: .upstream, message: "\(errType)\(errMessage)".trimmingCharacters(in: .whitespaces))
            }

            let text = decoded?.choices?.first?.message?.content?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !text.isEmpty else {
                throw AIServiceError(code: .upstream, message: "Groq returned an empty response.")
            }
            return text
        } catch let error as AIServiceError {
            throw toServiceError(error)
        } catch {
            if (error as NSError).domain == NSURLErrorDomain {
                throw AIServiceError(
                    code: .upstream,
                    message: "Network request blocked. Check internet access, blockers, and whether iOS-to-Groq requests are allowed in your environment."
                )
            }
            throw toServiceError(error)
        }
    }

    private static func toServiceError(_ error: Error) -> AIServiceError {
        if let serviceError = error as? AIServiceError {
            let normalized = serviceError.message.lowercased()
            if normalized.contains("rate limit") || normalized.contains("quota") || normalized.contains("too many requests") || normalized.contains("429") {
                return AIServiceError(
                    code: .quotaExceeded,
                    message: "Groq rate/quota limit reached. AI actions are temporarily disabled. Wait for reset or adjust your plan."
                )
            }
            return serviceError
        }

        let message = error.localizedDescription
        let normalized = message.lowercased()
        if normalized.contains("rate limit") || normalized.contains("quota") || normalized.contains("too many requests") || normalized.contains("429") {
            return AIServiceError(
                code: .quotaExceeded,
                message: "Groq rate/quota limit reached. AI actions are temporarily disabled. Wait for reset or adjust your plan."
            )
        }
        return AIServiceError(code: .upstream, message: message)
    }

    static func isQuotaExceededError(_ error: Error) -> Bool {
        guard let serviceError = error as? AIServiceError else { return false }
        return serviceError.code == .quotaExceeded
    }

    static func autoFillWord(word: String, targetLanguage: String) async throws -> AutoFillResult {
        do {
            let text = try await callGroq(
                prompt: "The learner studies \(targetLanguage). Return valid JSON only.\n" +
                "Word: \"\(word)\"\n" +
                "Tasks:\n" +
                "1) Provide the best English translation for this word.\n" +
                "2) Write a natural sentence in \(targetLanguage) that a native speaker would actually say using this word.\n" +
                "3) Translate that sentence into English.\n" +
                "4) Give concise etymology (or 'Unknown').\n" +
                "5) Give up to 6 close synonyms in the target language.\n" +
                "Output shape: {\"translation\":\"\",\"sampleUsage\":\"\",\"sampleUsageTranslation\":\"\",\"etymology\":\"\",\"synonyms\":[]}",
                jsonMode: true
            )
            let json = try extractJSONObject(text)
            return try JSONDecoder().decode(AutoFillResult.self, from: Data(json.utf8))
        } catch {
            throw toServiceError(error)
        }
    }

    static func expandWord(word: String, language: String) async throws -> WordEntry.AIExpansion {
        do {
            let text = try await callGroq(
                prompt: "Provide linguistic context for \"\(word)\" in \(language). Return JSON only with keys: exampleSentence, etymology, synonyms.",
                jsonMode: true
            )
            let json = try extractJSONObject(text)
            return try JSONDecoder().decode(WordEntry.AIExpansion.self, from: Data(json.utf8))
        } catch {
            throw toServiceError(error)
        }
    }

    static func generateEchoStory(words: [WordEntry], targetLanguage: String) async throws -> String {
        do {
            let wordList = words.map(\.word).joined(separator: ", ")
            return try await callGroq(
                prompt: "Write a short, natural story in \(targetLanguage) (max 150 words) using these words naturally: \(wordList). After the story, add an English translation under a heading 'English:'.",
                temperature: 0.6
            )
        } catch {
            throw toServiceError(error)
        }
    }
}
