import Foundation
#if canImport(AVFoundation)
@preconcurrency import AVFoundation
#endif

enum EchoLabServiceErrorCode {
    case invalidInput
    case misconfigured
    case upstream
}

struct EchoLabServiceError: LocalizedError {
    let code: EchoLabServiceErrorCode
    let message: String

    var errorDescription: String? { message }
}

enum EchoLabAIService {
    private static let defaultEndpoint = "https://openrouter.ai/api/v1/chat/completions"
    private static let defaultSentenceModel = "google/gemma-3n-e4b-it"
    private static let defaultTranscribeModel = "xiaomi/mimo-v2-omni"
    private static let defaultAudioModel = "openai/gpt-audio-mini"
    private static let defaultAudioVoice = "alloy"
    private static let defaultAudioFormat = "pcm16"
    private static let sourceTextHardLimit = 12_000
    private static let minimumExtractedTextLength = 60
    private static let maxAudioBytes = 20 * 1024 * 1024
    private static let maxAudioOutputBytes = 5 * 1024 * 1024
    private static let supportedUploadAudioExtensions: Set<String> = ["m4a", "mp3", "wav"]
    private static let videoContainerExtensions: Set<String> = []

    private enum AudioProviderStrategy {
        case priceSorted
        case defaultRouting
        case openAIOnly
    }

    private struct AudioSynthesisAttempt {
        let payload: [String: Any]
        let requestedFormat: String
    }

    private struct ExtractTextResponse: Decodable {
        struct Item: Decodable {
            let dutch: String
            let english: String
        }
        let sentences: [Item]
    }

    private struct ExtractAudioResponse: Decodable {
        struct Item: Decodable {
            let segmentId: String
            let dutch: String
            let english: String
        }
        let sentences: [Item]
    }

    private struct TranscriptionResponse: Decodable {
        struct Segment: Decodable {
            let id: String
            let text: String
            let startSec: Double
            let endSec: Double
        }
        let transcript: String
        let segments: [Segment]
    }

    private struct WordInsightResponse: Decodable {
        let lemma: String
        let englishGloss: String
        let contextExample: String
    }

    static func configuredAccessCode() -> String? {
        configuredValue(
            bundleKeys: ["ECHOLAB_ACCESS_CODE", "DUTCHLAB_ACCESS_CODE"],
            envKeys: ["ECHOLAB_ACCESS_CODE", "DUTCHLAB_ACCESS_CODE"]
        )
    }

    static func isAccessCodeValid(_ enteredCode: String) -> Bool {
        guard let configured = configuredAccessCode() else { return false }
        return enteredCode.trimmingCharacters(in: .whitespacesAndNewlines) == configured
    }

    static func canCallOpenRouter() -> Bool {
        configuredValue(
            bundleKeys: ["OPENROUTER_API_KEY"],
            envKeys: ["OPENROUTER_API_KEY"]
        ) != nil
    }

    static func mineFromText(
        sourceText: String,
        sentenceCount: Int,
        cefr: EchoLabCEFR,
        topic: String
    ) async throws -> [EchoLabSentence] {
        let cleanedSource = normalizedSourceText(sourceText)
        guard !cleanedSource.isEmpty else {
            throw EchoLabServiceError(code: .invalidInput, message: "Please provide source text.")
        }

        let normalizedCount = max(1, min(30, sentenceCount))
        let payload = makeTextExtractionPayload(
            sourceText: cleanedSource,
            sentenceCount: normalizedCount,
            cefr: cefr,
            topic: topic
        )
        let content = try await callOpenRouter(payload: payload)
        let json = try extractJSONObject(content)
        let decoded = try JSONDecoder().decode(ExtractTextResponse.self, from: Data(json.utf8))
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)

        return decoded.sentences.prefix(normalizedCount).compactMap { item in
            guard
                let dutch = sanitizedSentenceText(item.dutch),
                let english = sanitizedSentenceText(item.english, strict: false)
            else {
                return nil
            }

            return EchoLabSentence(
                id: UUID().uuidString,
                dutch: dutch,
                english: english,
                cefr: cefr,
                topic: topic,
                clipStartSec: nil,
                clipEndSec: nil,
                createdAt: nowMs
            )
        }
    }

    static func mineFromURL(
        urlString: String,
        sentenceCount: Int,
        cefr: EchoLabCEFR,
        topic: String
    ) async throws -> [EchoLabSentence] {
        let articleText = try await fetchArticleTextForURL(urlString: urlString)
        return try await mineFromText(
            sourceText: articleText,
            sentenceCount: sentenceCount,
            cefr: cefr,
            topic: topic
        )
    }

    static func fetchArticleTextForURL(urlString: String) async throws -> String {
        let urlText = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: urlText), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) else {
            throw EchoLabServiceError(code: .invalidInput, message: "Please enter a valid article URL.")
        }
        return try await fetchArticleText(from: url)
    }

    static func transcribeAudio(fileURL: URL) async throws -> EchoLabTranscript {
        let preparedInput = try await prepareTranscriptionInput(from: fileURL)
        let audioData = preparedInput.data

        guard !audioData.isEmpty else {
            throw EchoLabServiceError(code: .invalidInput, message: "Audio file is empty.")
        }
        guard audioData.count <= maxAudioBytes else {
            throw EchoLabServiceError(
                code: .invalidInput,
                message: "Audio file is too large. Please keep it under 20MB."
            )
        }

        let payload = makeTranscriptionPayload(
            audioBase64: audioData.base64EncodedString(),
            format: preparedInput.format
        )
        let content = try await callOpenRouter(payload: payload)
        let json = try extractJSONObject(content)
        let decoded = try decodeTranscriptionResponse(from: json)

        return EchoLabTranscript(
            transcript: decoded.transcript.trimmingCharacters(in: .whitespacesAndNewlines),
            segments: decoded.segments.map { segment in
                EchoLabAudioSegment(
                    id: segment.id,
                    text: segment.text.trimmingCharacters(in: .whitespacesAndNewlines),
                    startSec: max(0, segment.startSec),
                    endSec: max(segment.endSec, segment.startSec)
                )
            }
        )
    }

    static func mineFromAudio(
        fileURL: URL,
        sentenceCount: Int,
        cefr: EchoLabCEFR,
        topic: String
    ) async throws -> (transcript: EchoLabTranscript, sentences: [EchoLabSentence]) {
        let transcript = try await transcribeAudio(fileURL: fileURL)
        let sentences = try await extractLearningSentencesFromTranscript(
            transcript,
            sentenceCount: sentenceCount,
            cefr: cefr,
            topic: topic
        )
        return (transcript, sentences)
    }

    static func extractLearningSentencesFromTranscript(
        _ transcript: EchoLabTranscript,
        sentenceCount: Int,
        cefr: EchoLabCEFR,
        topic: String
    ) async throws -> [EchoLabSentence] {
        guard !transcript.segments.isEmpty else {
            throw EchoLabServiceError(code: .upstream, message: "No sentence segments were returned from transcription.")
        }

        let normalizedCount = max(1, min(30, sentenceCount))
        let payload = makeAudioExtractionPayload(
            segments: transcript.segments,
            sentenceCount: normalizedCount,
            cefr: cefr,
            topic: topic
        )
        let content = try await callOpenRouter(payload: payload)
        let json = try extractJSONObject(content)
        let decoded = try JSONDecoder().decode(ExtractAudioResponse.self, from: Data(json.utf8))
        let segmentsByID = Dictionary(uniqueKeysWithValues: transcript.segments.map { ($0.id, $0) })
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)

        let mapped: [EchoLabSentence] = decoded.sentences.prefix(normalizedCount).compactMap { item in
            guard
                let seg = segmentsByID[item.segmentId],
                let dutch = sanitizedSentenceText(item.dutch),
                let english = sanitizedSentenceText(item.english, strict: false)
            else {
                return nil
            }
            return EchoLabSentence(
                id: UUID().uuidString,
                dutch: dutch,
                english: english,
                cefr: cefr,
                topic: topic,
                clipStartSec: seg.startSec,
                clipEndSec: seg.endSec,
                createdAt: nowMs
            )
        }

        return mapped
    }

    static func wordInsight(
        word: String,
        sentence: String,
        sentenceEnglish: String
    ) async throws -> EchoLabWordInsight {
        let cleanedWord = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedWord.isEmpty else {
            throw EchoLabServiceError(code: .invalidInput, message: "Word is required.")
        }

        let payload = makeWordInsightPayload(
            word: cleanedWord,
            sentence: sentence,
            sentenceEnglish: sentenceEnglish
        )
        let content = try await callOpenRouter(payload: payload)
        let json = try extractJSONObject(content)
        let decoded = try JSONDecoder().decode(WordInsightResponse.self, from: Data(json.utf8))
        let lemma = normalizeLemma(decoded.lemma, fallback: cleanedWord)
        let gloss = sanitizedSentenceText(decoded.englishGloss, strict: false) ?? cleanedWord
        let context = sanitizedSentenceText(decoded.contextExample, strict: false) ?? sentence
        return EchoLabWordInsight(lemma: lemma, englishGloss: gloss, contextExample: context)
    }

    static func synthesizeDutchAudio(text: String, speed: Double) async throws -> (data: Data, fileExtension: String) {
        let normalized = normalizedSourceText(text)
        guard !normalized.isEmpty else {
            throw EchoLabServiceError(code: .invalidInput, message: "No Dutch sentence provided for audio.")
        }

        let attempts = makeAudioSynthesisAttemptPayloads(
            text: normalized,
            speed: max(0.6, min(1.15, speed))
        )
        var lastError: EchoLabServiceError?

        for attempt in attempts {
            do {
                let rawData = try await streamAudioFromOpenRouter(payload: attempt.payload)
                guard !rawData.isEmpty else {
                    lastError = EchoLabServiceError(code: .upstream, message: "No audio stream was returned.")
                    continue
                }
                if rawData.count > maxAudioOutputBytes {
                    lastError = EchoLabServiceError(code: .upstream, message: "Generated audio is too large to play.")
                    continue
                }
                let normalized = normalizeGeneratedAudio(rawData, format: attempt.requestedFormat)
                return normalized
            } catch let error as EchoLabServiceError {
                lastError = error
                if shouldRetryWithNextAudioAttempt(error) {
                    continue
                }
                throw error
            }
        }

        if let lastError {
            let lowerMessage = lastError.message.lowercased()
            if lowerMessage.contains("provider returned error") || lowerMessage.contains("no endpoints found") {
                throw EchoLabServiceError(
                    code: .upstream,
                    message: "Provider returned error for natural audio after fallback attempts. Please retry in a moment."
                )
            }
            throw lastError
        }

        throw EchoLabServiceError(code: .upstream, message: "Natural audio is temporarily unavailable.")
    }

    private static func normalizedSourceText(_ raw: String) -> String {
        let collapsed = raw
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if collapsed.count <= sourceTextHardLimit {
            return collapsed
        }
        let index = collapsed.index(collapsed.startIndex, offsetBy: sourceTextHardLimit)
        return String(collapsed[..<index])
    }

    private static func fetchArticleText(from url: URL) async throws -> String {
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
        request.setValue("nl-NL,nl;q=0.9,en;q=0.8", forHTTPHeaderField: "Accept-Language")
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard (200..<300).contains(status) else {
                throw EchoLabServiceError(code: .upstream, message: "Could not fetch article content (\(status)).")
            }

            guard let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                throw EchoLabServiceError(code: .upstream, message: "Article response could not be decoded.")
            }
            let extracted = extractVisibleTextFromHTML(html)
            guard extracted.count >= minimumExtractedTextLength else {
                throw EchoLabServiceError(
                    code: .upstream,
                    message: "Could not extract enough readable article text. Try pasting text directly."
                )
            }
            return normalizedSourceText(extracted)
        } catch let error as EchoLabServiceError {
            throw error
        } catch {
            throw EchoLabServiceError(code: .upstream, message: "Failed to fetch article text: \(error.localizedDescription)")
        }
    }

    private static func extractVisibleTextFromHTML(_ html: String) -> String {
        let jsonLDArticleText = extractArticleBodyFromJSONLD(html)
        let paragraphText = extractParagraphTextFromHTML(html)

        var output = html
        output = output.replacingOccurrences(of: "(?is)<script[^>]*>.*?</script>", with: " ", options: .regularExpression)
        output = output.replacingOccurrences(of: "(?is)<style[^>]*>.*?</style>", with: " ", options: .regularExpression)
        output = output.replacingOccurrences(of: "(?is)<noscript[^>]*>.*?</noscript>", with: " ", options: .regularExpression)
        output = output.replacingOccurrences(of: "(?is)<[^>]+>", with: " ", options: .regularExpression)
        output = decodeHTMLEntities(output)
        output = output.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        let stripped = output.trimmingCharacters(in: .whitespacesAndNewlines)

        let candidates = [jsonLDArticleText, paragraphText, stripped]
            .map { normalizedSourceText($0) }
            .filter { !$0.isEmpty }
            .sorted { $0.count > $1.count }
        return candidates.first ?? ""
    }

    private static func extractParagraphTextFromHTML(_ html: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: "(?is)<p[^>]*>(.*?)</p>") else {
            return ""
        }
        let nsRange = NSRange(html.startIndex..<html.endIndex, in: html)
        var paragraphs: [String] = []

        for match in regex.matches(in: html, options: [], range: nsRange) {
            guard match.numberOfRanges > 1,
                  let range = Range(match.range(at: 1), in: html) else {
                continue
            }
            let raw = String(html[range])
            let cleaned = raw
                .replacingOccurrences(of: "(?is)<[^>]+>", with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let decoded = decodeHTMLEntities(cleaned)
                .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if decoded.count >= 30 {
                paragraphs.append(decoded)
            }
        }

        return paragraphs.joined(separator: "\n")
    }

    private static func extractArticleBodyFromJSONLD(_ html: String) -> String {
        guard let regex = try? NSRegularExpression(
            pattern: "(?is)<script[^>]*type=[\"']application/ld\\+json[\"'][^>]*>(.*?)</script>"
        ) else {
            return ""
        }

        let nsRange = NSRange(html.startIndex..<html.endIndex, in: html)
        var best = ""

        for match in regex.matches(in: html, options: [], range: nsRange) {
            guard match.numberOfRanges > 1,
                  let range = Range(match.range(at: 1), in: html) else {
                continue
            }
            let jsonString = String(html[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard let data = jsonString.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) else {
                continue
            }

            if let candidate = articleBodyString(from: object), candidate.count > best.count {
                best = candidate
            }
        }

        return best
    }

    private static func articleBodyString(from jsonObject: Any) -> String? {
        if let array = jsonObject as? [Any] {
            var best: String?
            for child in array {
                if let candidate = articleBodyString(from: child),
                   (best == nil || candidate.count > best!.count) {
                    best = candidate
                }
            }
            return best
        }

        guard let dictionary = jsonObject as? [String: Any] else {
            return nil
        }

        if let articleBody = dictionary["articleBody"] as? String {
            return decodeHTMLEntities(articleBody)
                .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        if let graph = dictionary["@graph"] {
            return articleBodyString(from: graph)
        }

        var bestNested: String?
        for value in dictionary.values {
            if let nested = articleBodyString(from: value),
               (bestNested == nil || nested.count > bestNested!.count) {
                bestNested = nested
            }
        }
        return bestNested
    }

    private static func decodeHTMLEntities(_ text: String) -> String {
        var decoded = text
        let replacements: [String: String] = [
            "&nbsp;": " ",
            "&amp;": "&",
            "&quot;": "\"",
            "&apos;": "'",
            "&#39;": "'",
            "&lt;": "<",
            "&gt;": ">",
            "&euro;": "€"
        ]
        for (entity, value) in replacements {
            decoded = decoded.replacingOccurrences(of: entity, with: value)
        }
        return decoded
    }

    private static func sanitizedSentenceText(_ raw: String, strict: Bool = true) -> String? {
        EchoLabSentence.sanitizedText(raw, strict: strict)
    }

    private static func normalizeLemma(_ raw: String, fallback: String) -> String {
        let base = sanitizedSentenceText(raw, strict: false)
            ?? sanitizedSentenceText(fallback, strict: false)
            ?? fallback
        return base
            .lowercased()
            .replacingOccurrences(of: "^[^\\p{L}]+|[^\\p{L}]+$", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func makeTextExtractionPayload(
        sourceText: String,
        sentenceCount: Int,
        cefr: EchoLabCEFR,
        topic: String
    ) -> [String: Any] {
        let prompt = """
        You are helping Dutch learners mine useful study sentences.
        Rules:
        1) Output exactly \(sentenceCount) Dutch sentences.
        2) Sentences must match CEFR \(cefr.rawValue).
        3) Focus topic: \(topic).
        4) Choose natural, high-frequency, standalone Dutch sentences.
        5) No sentence fragments. No duplicates.
        6) Provide clear English translation for each sentence.
        Return JSON only.

        Source text:
        \(sourceText)
        """

        return [
            "model": sentenceModel(),
            "messages": [
                ["role": "user", "content": prompt]
            ],
            "temperature": 0.2,
            "provider": [
                "sort": "price"
            ],
            "response_format": [
                "type": "json_schema",
                "json_schema": [
                    "name": "dutch_sentence_batch",
                    "strict": true,
                    "schema": [
                        "type": "object",
                        "properties": [
                            "sentences": [
                                "type": "array",
                                "items": [
                                    "type": "object",
                                    "properties": [
                                        "dutch": ["type": "string"],
                                        "english": ["type": "string"]
                                    ],
                                    "required": ["dutch", "english"],
                                    "additionalProperties": false
                                ]
                            ]
                        ],
                        "required": ["sentences"],
                        "additionalProperties": false
                    ]
                ]
            ]
        ]
    }

    private static func makeTranscriptionPayload(audioBase64: String, format: String) -> [String: Any] {
        let prompt = """
        Transcribe this Dutch audio into readable Dutch text.
        Return JSON only with:
        - transcript: full Dutch transcript
        - segments: array of sentence-level segments with id, text, startSec, endSec
        Keep segments short and natural for learners to repeat.
        """

        return [
            "model": transcribeModel(),
            "messages": [
                [
                    "role": "user",
                    "content": [
                        ["type": "text", "text": prompt],
                        ["type": "input_audio", "input_audio": ["data": audioBase64, "format": format]]
                    ]
                ]
            ],
            "temperature": 0.0,
            "provider": [
                "sort": "price"
            ],
            "response_format": [
                "type": "json_schema",
                "json_schema": [
                    "name": "dutch_audio_transcript",
                    "strict": true,
                    "schema": [
                        "type": "object",
                        "properties": [
                            "transcript": ["type": "string"],
                            "segments": [
                                "type": "array",
                                "items": [
                                    "type": "object",
                                    "properties": [
                                        "id": ["type": "string"],
                                        "text": ["type": "string"],
                                        "startSec": ["type": "number"],
                                        "endSec": ["type": "number"]
                                    ],
                                    "required": ["id", "text", "startSec", "endSec"],
                                    "additionalProperties": false
                                ]
                            ]
                        ],
                        "required": ["transcript", "segments"],
                        "additionalProperties": false
                    ]
                ]
            ]
        ]
    }

    private static func makeAudioExtractionPayload(
        segments: [EchoLabAudioSegment],
        sentenceCount: Int,
        cefr: EchoLabCEFR,
        topic: String
    ) -> [String: Any] {
        let segmentList = segments.map { segment in
            "\(segment.id) [\(String(format: "%.2f", segment.startSec))-\(String(format: "%.2f", segment.endSec))]: \(segment.text)"
        }.joined(separator: "\n")

        let prompt = """
        You are helping Dutch learners choose the best repeatable sentences from transcribed Dutch audio.
        Rules:
        1) Output exactly \(sentenceCount) items.
        2) CEFR level: \(cefr.rawValue).
        3) Topic focus: \(topic).
        4) Use only sentence IDs provided below.
        5) For each item include: segmentId, dutch, english.
        6) dutch should match the selected segment text exactly or with minor punctuation cleanup.
        Return JSON only.

        Segments:
        \(segmentList)
        """

        return [
            "model": sentenceModel(),
            "messages": [
                ["role": "user", "content": prompt]
            ],
            "temperature": 0.2,
            "provider": [
                "sort": "price"
            ],
            "response_format": [
                "type": "json_schema",
                "json_schema": [
                    "name": "dutch_audio_sentence_batch",
                    "strict": true,
                    "schema": [
                        "type": "object",
                        "properties": [
                            "sentences": [
                                "type": "array",
                                "items": [
                                    "type": "object",
                                    "properties": [
                                        "segmentId": ["type": "string"],
                                        "dutch": ["type": "string"],
                                        "english": ["type": "string"]
                                    ],
                                    "required": ["segmentId", "dutch", "english"],
                                    "additionalProperties": false
                                ]
                            ]
                        ],
                        "required": ["sentences"],
                        "additionalProperties": false
                    ]
                ]
            ]
        ]
    }

    private static func makeWordInsightPayload(
        word: String,
        sentence: String,
        sentenceEnglish: String
    ) -> [String: Any] {
        let prompt = """
        You are helping a Dutch learner add one word as a study knot.
        Return JSON only with:
        - lemma (Dutch base form)
        - englishGloss (short meaning in English, 1-6 words)
        - contextExample (short Dutch context sentence using this word)

        Word: \(word)
        Dutch sentence context: \(sentence)
        English sentence translation: \(sentenceEnglish)
        """

        return [
            "model": sentenceModel(),
            "messages": [
                ["role": "user", "content": prompt]
            ],
            "temperature": 0.1,
            "provider": [
                "sort": "price"
            ],
            "response_format": [
                "type": "json_schema",
                "json_schema": [
                    "name": "dutch_word_insight",
                    "strict": true,
                    "schema": [
                        "type": "object",
                        "properties": [
                            "lemma": ["type": "string"],
                            "englishGloss": ["type": "string"],
                            "contextExample": ["type": "string"]
                        ],
                        "required": ["lemma", "englishGloss", "contextExample"],
                        "additionalProperties": false
                    ]
                ]
            ]
        ]
    }

    private static func makeAudioSynthesisPayload(
        text: String,
        speed: Double,
        voice: String,
        format: String,
        providerStrategy: AudioProviderStrategy
    ) -> [String: Any] {
        let boundedSpeed = String(format: "%.2f", max(0.6, min(1.15, speed)))
        let prompt = """
        Read this Dutch sentence naturally with a clear Dutch accent.
        Speed: \(boundedSpeed)x.
        Sentence: \(text)
        """

        var payload: [String: Any] = [
            "model": audioModel(),
            "stream": true,
            "modalities": ["text", "audio"],
            "audio": [
                "voice": voice,
                "format": format
            ],
            "messages": [
                [
                    "role": "system",
                    "content": "Speak only in natural Dutch pronunciation and do not add extra words."
                ],
                [
                    "role": "user",
                    "content": prompt
                ]
            ]
        ]

        switch providerStrategy {
        case .priceSorted:
            payload["provider"] = [
                "sort": "price"
            ]
        case .defaultRouting:
            break
        case .openAIOnly:
            payload["provider"] = [
                "only": ["openai"],
                "allow_fallbacks": false
            ]
        }

        return payload
    }

    private static func makeAudioSynthesisAttemptPayloads(text: String, speed: Double) -> [AudioSynthesisAttempt] {
        let baseVoice = audioOutputVoice()
        let configuredFormat = audioOutputFormat()
        // OpenRouter's gpt-audio-mini streaming currently requires pcm16 output.
        let baseFormat = "pcm16"
        let fallbackVoice = ["alloy", "nova", "shimmer"].first(where: { $0 != baseVoice }) ?? "alloy"

        var attempts: [AudioSynthesisAttempt] = [
            AudioSynthesisAttempt(
                payload: makeAudioSynthesisPayload(
                    text: text,
                    speed: speed,
                    voice: baseVoice,
                    format: baseFormat,
                    providerStrategy: .priceSorted
                ),
                requestedFormat: baseFormat
            ),
            AudioSynthesisAttempt(
                payload: makeAudioSynthesisPayload(
                    text: text,
                    speed: speed,
                    voice: baseVoice,
                    format: baseFormat,
                    providerStrategy: .defaultRouting
                ),
                requestedFormat: baseFormat
            ),
            AudioSynthesisAttempt(
                payload: makeAudioSynthesisPayload(
                    text: text,
                    speed: speed,
                    voice: baseVoice,
                    format: baseFormat,
                    providerStrategy: .openAIOnly
                ),
                requestedFormat: baseFormat
            ),
            AudioSynthesisAttempt(
                payload: makeAudioSynthesisPayload(
                    text: text,
                    speed: speed,
                    voice: fallbackVoice,
                    format: baseFormat,
                    providerStrategy: .openAIOnly
                ),
                requestedFormat: baseFormat
            )
        ]

        if configuredFormat != baseFormat {
            attempts.append(
                AudioSynthesisAttempt(
                    payload: makeAudioSynthesisPayload(
                        text: text,
                        speed: speed,
                        voice: baseVoice,
                        format: configuredFormat,
                        providerStrategy: .defaultRouting
                    ),
                    requestedFormat: configuredFormat
                )
            )
        }

        return attempts
    }

    private static func callOpenRouter(payload: [String: Any]) async throws -> String {
        let requestBundle = try makeOpenRouterRequest(payload: payload, user: "echoknot-echo-studio")

        do {
            return try await performOpenRouterRequest(requestBundle.request)
        } catch {
            if requestBundle.isCustom,
               shouldRetryWithDefaultEndpoint(error),
               let defaultURL = URL(string: defaultEndpoint) {
                var fallbackRequest = requestBundle.request
                fallbackRequest.url = defaultURL
                do {
                    return try await performOpenRouterRequest(fallbackRequest)
                } catch let fallbackError as EchoLabServiceError {
                    throw fallbackError
                } catch {
                    throw EchoLabServiceError(code: .upstream, message: "OpenRouter request failed: \(error.localizedDescription)")
                }
            }

            if let serviceError = error as? EchoLabServiceError {
                throw serviceError
            }
            throw EchoLabServiceError(code: .upstream, message: "OpenRouter request failed: \(error.localizedDescription)")
        }
    }

    private static func streamAudioFromOpenRouter(payload: [String: Any]) async throws -> Data {
        let requestBundle = try makeOpenRouterRequest(payload: payload, user: "echoknot-echo-studio-audio")

        do {
            return try await performOpenRouterStreamRequest(requestBundle.request)
        } catch {
            if requestBundle.isCustom,
               shouldRetryWithDefaultEndpoint(error),
               let defaultURL = URL(string: defaultEndpoint) {
                var fallbackRequest = requestBundle.request
                fallbackRequest.url = defaultURL
                do {
                    return try await performOpenRouterStreamRequest(fallbackRequest)
                } catch let fallbackError as EchoLabServiceError {
                    throw fallbackError
                } catch {
                    throw EchoLabServiceError(code: .upstream, message: "OpenRouter request failed: \(error.localizedDescription)")
                }
            }

            if let serviceError = error as? EchoLabServiceError {
                throw serviceError
            }
            throw EchoLabServiceError(code: .upstream, message: "OpenRouter request failed: \(error.localizedDescription)")
        }
    }

    private static func makeOpenRouterRequest(payload: [String: Any], user: String) throws -> (request: URLRequest, isCustom: Bool) {
        let endpointConfig: (url: URL, isCustom: Bool)
        if let resolved = try? resolveEndpointWithSource() {
            endpointConfig = resolved
        } else if let fallback = validatedHTTPURL(defaultEndpoint) {
            endpointConfig = (fallback, false)
        } else {
            throw EchoLabServiceError(code: .misconfigured, message: "Invalid default OpenRouter endpoint.")
        }
        let apiKey = try resolveAPIKey()

        var request = URLRequest(url: endpointConfig.url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("echoknot-ios", forHTTPHeaderField: "X-Title")

        var requestPayload = payload
        if requestPayload["user"] == nil {
            requestPayload["user"] = user
        }

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: requestPayload)
        } catch {
            throw EchoLabServiceError(code: .misconfigured, message: "Failed to encode AI request payload.")
        }
        return (request, endpointConfig.isCustom)
    }

    private static func performOpenRouterStreamRequest(_ request: URLRequest) async throws -> Data {
        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0

        if status < 200 || status >= 300 {
            let raw = try await readAllFromByteStream(bytes)
            let jsonObject = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any]
            let upstreamMessage = ((jsonObject?["error"] as? [String: Any])?["message"] as? String)
                ?? "OpenRouter request failed (\(status))."
            throw EchoLabServiceError(code: .upstream, message: upstreamMessage)
        }

        var audioData = Data()
        var streamedBase64Chunks: [String] = []
        var eventLines: [String] = []
        var rawLines: [String] = []

        for try await rawLine in bytes.lines {
            rawLines.append(rawLine)
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty {
                if !eventLines.isEmpty {
                    try appendAudioChunk(from: eventLines.joined(separator: "\n"), to: &streamedBase64Chunks)
                    eventLines.removeAll(keepingCapacity: true)
                }
                continue
            }
            if line.hasPrefix("data:") {
                let payload = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                eventLines.append(payload)
            }
        }

        if !eventLines.isEmpty {
            try appendAudioChunk(from: eventLines.joined(separator: "\n"), to: &streamedBase64Chunks)
        }

        if let decodedStream = decodeAudioData(fromBase64Chunks: streamedBase64Chunks) {
            audioData = decodedStream
        }

        if audioData.isEmpty {
            let transcript = rawLines.joined(separator: "\n")
            var recoveredChunks: [String] = []
            if let transcriptData = transcript.data(using: .utf8),
               let jsonObject = (try? JSONSerialization.jsonObject(with: transcriptData)) as? [String: Any] {
                recoveredChunks.append(contentsOf: audioDataChunks(from: jsonObject))
            }

            for rawLine in rawLines {
                let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty,
                      let lineData = trimmed.data(using: .utf8),
                      let lineJSON = (try? JSONSerialization.jsonObject(with: lineData)) as? [String: Any] else {
                    continue
                }
                recoveredChunks.append(contentsOf: audioDataChunks(from: lineJSON))
            }

            recoveredChunks.append(contentsOf: extractBase64AudioChunks(fromRawStream: transcript))
            if let recovered = decodeAudioData(fromBase64Chunks: recoveredChunks) {
                audioData = recovered
            }
        }

        guard !audioData.isEmpty else {
            throw EchoLabServiceError(
                code: .upstream,
                message: "OpenRouter returned no playable audio. Please try another sentence."
            )
        }
        return audioData
    }

    private static func extractBase64AudioChunks(fromRawStream raw: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: #""data"\s*:\s*"([A-Za-z0-9+/_=-]+)""#) else {
            return []
        }
        let nsRange = NSRange(raw.startIndex..<raw.endIndex, in: raw)
        return regex.matches(in: raw, range: nsRange).compactMap { match in
            guard match.numberOfRanges > 1,
                  let range = Range(match.range(at: 1), in: raw) else {
                return nil
            }
            return String(raw[range])
        }
    }

    private static func decodeAudioData(fromBase64Chunks chunks: [String]) -> Data? {
        guard !chunks.isEmpty else { return nil }

        let joined = chunks
            .joined()
            .replacingOccurrences(of: "\\s+", with: "", options: .regularExpression)
        if let decoded = Data(base64Encoded: joined, options: [.ignoreUnknownCharacters]),
           !decoded.isEmpty {
            return decoded
        }

        var fallback = Data()
        for chunk in chunks {
            let cleaned = chunk
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "\\s+", with: "", options: .regularExpression)
            guard !cleaned.isEmpty else { continue }
            if let decoded = Data(base64Encoded: cleaned, options: [.ignoreUnknownCharacters]) {
                fallback.append(decoded)
            }
        }
        return fallback.isEmpty ? nil : fallback
    }

    private static func readAllFromByteStream(_ bytes: URLSession.AsyncBytes) async throws -> Data {
        var data = Data()
        for try await chunk in bytes {
            data.append(chunk)
        }
        return data
    }

    private static func appendAudioChunk(from sseData: String, to base64Chunks: inout [String]) throws {
        let payload = sseData.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !payload.isEmpty else { return }
        if payload == "[DONE]" {
            return
        }

        guard let data = payload.data(using: .utf8),
              let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            return
        }
        if let errorObj = json["error"] as? [String: Any] {
            let upstreamMessage = (errorObj["message"] as? String) ?? "OpenRouter returned an audio error."
            throw EchoLabServiceError(code: .upstream, message: upstreamMessage)
        }

        for base64Chunk in audioDataChunks(from: json) {
            base64Chunks.append(base64Chunk)
        }
    }

    private static func audioDataChunks(from json: [String: Any]) -> [String] {
        var chunks: [String] = []

        if let choices = json["choices"] as? [[String: Any]] {
            for choice in choices {
                if let delta = choice["delta"] as? [String: Any] {
                    collectAudioData(in: delta, into: &chunks)
                }
                if let message = choice["message"] as? [String: Any] {
                    collectAudioData(in: message, into: &chunks)
                }
            }
        }

        collectAudioData(in: json, into: &chunks)
        return chunks
    }

    private static func collectAudioData(in object: [String: Any], into chunks: inout [String]) {
        if let audio = object["audio"] as? [String: Any],
           let data = audio["data"] as? String {
            chunks.append(data)
        }
        if let outputAudio = object["output_audio"] as? [String: Any],
           let data = outputAudio["data"] as? String {
            chunks.append(data)
        }
        if let data = object["audio_data"] as? String {
            chunks.append(data)
        }
        if let content = object["content"] as? [[String: Any]] {
            for part in content {
                if let audio = part["audio"] as? [String: Any],
                   let data = audio["data"] as? String {
                    chunks.append(data)
                }
                if let outputAudio = part["output_audio"] as? [String: Any],
                   let data = outputAudio["data"] as? String {
                    chunks.append(data)
                }
            }
        }
    }

    private static func performOpenRouterRequest(_ request: URLRequest) async throws -> String {
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let jsonObject = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]

        if status < 200 || status >= 300 {
            let upstreamMessage = ((jsonObject?["error"] as? [String: Any])?["message"] as? String)
                ?? "OpenRouter request failed (\(status))."
            throw EchoLabServiceError(code: .upstream, message: upstreamMessage)
        }

        if let errorObj = jsonObject?["error"] as? [String: Any] {
            let upstreamMessage = (errorObj["message"] as? String) ?? "OpenRouter returned an error."
            throw EchoLabServiceError(code: .upstream, message: upstreamMessage)
        }

        guard let content = firstMessageContent(from: jsonObject), !content.isEmpty else {
            throw EchoLabServiceError(code: .upstream, message: "OpenRouter returned an empty response.")
        }
        return content
    }

    private static func shouldRetryWithDefaultEndpoint(_ error: Error) -> Bool {
        let nsError = error as NSError
        guard nsError.domain == NSURLErrorDomain else { return false }
        let retriableCodes: Set<Int> = [
            URLError.cannotFindHost.rawValue,
            URLError.cannotConnectToHost.rawValue,
            URLError.dnsLookupFailed.rawValue,
            URLError.networkConnectionLost.rawValue
        ]
        return retriableCodes.contains(nsError.code)
    }

    private static func shouldRetryWithNextAudioAttempt(_ error: EchoLabServiceError) -> Bool {
        guard error.code == .upstream else { return false }
        let message = error.message.lowercased()
        if message.contains("invalid api key")
            || message.contains("unauthorized")
            || message.contains("insufficient credits")
            || message.contains("quota") {
            return false
        }
        return true
    }

    private static func firstMessageContent(from jsonObject: [String: Any]?) -> String? {
        guard
            let jsonObject,
            let choices = jsonObject["choices"] as? [[String: Any]],
            let first = choices.first,
            let message = first["message"] as? [String: Any]
        else {
            return nil
        }

        if let content = message["content"] as? String {
            return content.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        if let parts = message["content"] as? [[String: Any]] {
            let texts = parts.compactMap { part -> String? in
                if let text = part["text"] as? String { return text }
                return nil
            }
            return texts.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        }

        return nil
    }

    private static func extractJSONObject(_ text: String) throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("{"), trimmed.hasSuffix("}") {
            return trimmed
        }

        guard let start = trimmed.firstIndex(of: "{"),
              let end = trimmed.lastIndex(of: "}"),
              start < end else {
            throw EchoLabServiceError(code: .upstream, message: "Model did not return valid JSON.")
        }
        return String(trimmed[start...end])
    }

    private static func decodeTranscriptionResponse(from json: String) throws -> TranscriptionResponse {
        let data = Data(json.utf8)
        if let strict = try? JSONDecoder().decode(TranscriptionResponse.self, from: data) {
            return strict
        }

        guard let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw EchoLabServiceError(code: .upstream, message: "Model did not return valid transcript JSON.")
        }

        let transcriptText = (
            (object["transcript"] as? String)
            ?? (object["text"] as? String)
            ?? ""
        ).trimmingCharacters(in: .whitespacesAndNewlines)

        let rawSegments = object["segments"] as? [[String: Any]] ?? []
        var cursorSec = 0.0
        var segments: [TranscriptionResponse.Segment] = rawSegments.enumerated().compactMap { index, raw in
            let text = (
                (raw["text"] as? String)
                ?? (raw["sentence"] as? String)
                ?? (raw["dutch"] as? String)
                ?? ""
            ).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return nil }

            let id = (
                (raw["id"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            ).flatMap { $0.isEmpty ? nil : $0 } ?? "s\(index + 1)"

            let startCandidate = transcriptionSeconds(from: raw["startSec"])
                ?? transcriptionSeconds(from: raw["start"])
                ?? transcriptionSeconds(from: raw["start_time"])
                ?? transcriptionSeconds(from: raw["from"])
            let endCandidate = transcriptionSeconds(from: raw["endSec"])
                ?? transcriptionSeconds(from: raw["end"])
                ?? transcriptionSeconds(from: raw["end_time"])
                ?? transcriptionSeconds(from: raw["to"])

            let startSec = startCandidate ?? cursorSec
            let endSec = max(endCandidate ?? (startSec + estimatedSegmentDurationSec(text)), startSec)
            cursorSec = max(cursorSec, endSec)
            return .init(id: id, text: text, startSec: startSec, endSec: endSec)
        }

        if segments.isEmpty, !transcriptText.isEmpty {
            let sentenceSplits = transcriptText
                .components(separatedBy: CharacterSet(charactersIn: ".!?"))
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            var rolling = 0.0
            segments = sentenceSplits.enumerated().map { index, sentence in
                let duration = estimatedSegmentDurationSec(sentence)
                let start = rolling
                let end = start + duration
                rolling = end
                return .init(id: "s\(index + 1)", text: sentence, startSec: start, endSec: end)
            }
        }

        guard !transcriptText.isEmpty || !segments.isEmpty else {
            throw EchoLabServiceError(code: .upstream, message: "Model did not return a usable transcript.")
        }

        let transcript = transcriptText.isEmpty
            ? segments.map(\.text).joined(separator: " ")
            : transcriptText
        return .init(transcript: transcript, segments: segments)
    }

    private static func transcriptionSeconds(from value: Any?) -> Double? {
        if let number = value as? Double { return number }
        if let number = value as? Int { return Double(number) }
        guard let raw = value as? String else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let numeric = Double(trimmed.replacingOccurrences(of: ",", with: ".")) {
            return numeric
        }

        let parts = trimmed
            .split(separator: ":")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".") }
        guard !parts.isEmpty, parts.count <= 3 else { return nil }

        var total = 0.0
        for part in parts {
            guard let component = Double(part) else { return nil }
            total = total * 60 + component
        }
        return total
    }

    private static func estimatedSegmentDurationSec(_ text: String) -> Double {
        let words = text.split(whereSeparator: \.isWhitespace).count
        let estimate = max(2.0, Double(words) * 0.45)
        return min(estimate, 12.0)
    }

    private static func prepareTranscriptionInput(from fileURL: URL) async throws -> (data: Data, format: String) {
        let ext = fileURL.pathExtension.lowercased()
        guard supportedUploadAudioExtensions.contains(ext) else {
            throw EchoLabServiceError(
                code: .invalidInput,
                message: "Unsupported audio format. Please use m4a, mp3, or wav."
            )
        }

        if videoContainerExtensions.contains(ext) {
#if canImport(AVFoundation)
            let extractedURL = try await extractM4AAudioTrack(from: fileURL)
            defer { try? FileManager.default.removeItem(at: extractedURL) }
            do {
                let data = try Data(contentsOf: extractedURL)
                return (data, "m4a")
            } catch {
                throw EchoLabServiceError(code: .invalidInput, message: "Could not read extracted audio track.")
            }
#else
            throw EchoLabServiceError(
                code: .invalidInput,
                message: "This build does not support extracting audio tracks from video files."
            )
#endif
        }

        do {
            let data = try Data(contentsOf: fileURL)
            return (data, audioFormat(from: fileURL))
        } catch {
            throw EchoLabServiceError(code: .invalidInput, message: "Could not read audio file.")
        }
    }

#if canImport(AVFoundation)
    private final class ExportSessionBox: @unchecked Sendable {
        let export: AVAssetExportSession

        init(_ export: AVAssetExportSession) {
            self.export = export
        }
    }

    private static func extractM4AAudioTrack(from sourceURL: URL) async throws -> URL {
        let asset = AVURLAsset(url: sourceURL)
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        guard !audioTracks.isEmpty else {
            throw EchoLabServiceError(code: .invalidInput, message: "Selected media file has no audio track.")
        }

        guard let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw EchoLabServiceError(code: .invalidInput, message: "Could not prepare media file for transcription.")
        }

        let fm = FileManager.default
        let outputDir = fm.temporaryDirectory.appendingPathComponent("echo-lab-transcribe-audio", isDirectory: true)
        if !fm.fileExists(atPath: outputDir.path) {
            try fm.createDirectory(at: outputDir, withIntermediateDirectories: true)
        }
        let outputURL = outputDir.appendingPathComponent("\(UUID().uuidString).m4a")
        try? fm.removeItem(at: outputURL)

        export.outputURL = outputURL
        export.outputFileType = .m4a
        export.shouldOptimizeForNetworkUse = false

        let exportBox = ExportSessionBox(export)
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            exportBox.export.exportAsynchronously {
                switch exportBox.export.status {
                case .completed:
                    continuation.resume()
                case .failed:
                    continuation.resume(
                        throwing: exportBox.export.error ?? EchoLabServiceError(
                            code: .invalidInput,
                            message: "Failed to extract audio track from selected media."
                        )
                    )
                case .cancelled:
                    continuation.resume(throwing: EchoLabServiceError(code: .invalidInput, message: "Media extraction was cancelled."))
                default:
                    continuation.resume(
                        throwing: EchoLabServiceError(
                            code: .invalidInput,
                            message: "Failed to extract audio track from selected media."
                        )
                    )
                }
            }
        }

        return outputURL
    }
#endif

    private static func audioFormat(from url: URL) -> String {
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "wav": return "wav"
        case "mp3": return "mp3"
        case "m4a": return "m4a"
        case "aac": return "aac"
        case "ogg": return "ogg"
        case "flac": return "flac"
        default: return "m4a"
        }
    }

    private static func resolveEndpointWithSource() throws -> (url: URL, isCustom: Bool) {
        if let full = configuredValue(
            bundleKeys: ["OPENROUTER_CHAT_COMPLETIONS_URL"],
            envKeys: ["OPENROUTER_CHAT_COMPLETIONS_URL"]
        ) {
            guard let url = validatedHTTPURL(full) else {
                throw EchoLabServiceError(code: .misconfigured, message: "Invalid OPENROUTER_CHAT_COMPLETIONS_URL.")
            }
            return (url, true)
        }

        if let base = configuredValue(
            bundleKeys: ["OPENROUTER_BASE_URL"],
            envKeys: ["OPENROUTER_BASE_URL"]
        ) {
            let trimmed = base.hasSuffix("/") ? String(base.dropLast()) : base
            let full = trimmed.hasSuffix("/chat/completions") ? trimmed : "\(trimmed)/chat/completions"
            guard let url = validatedHTTPURL(full) else {
                throw EchoLabServiceError(code: .misconfigured, message: "Invalid OPENROUTER_BASE_URL.")
            }
            return (url, true)
        }

        guard let fallback = validatedHTTPURL(defaultEndpoint) else {
            throw EchoLabServiceError(code: .misconfigured, message: "Invalid default OpenRouter endpoint.")
        }
        return (fallback, false)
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

    private static func resolveAPIKey() throws -> String {
        if let key = configuredValue(
            bundleKeys: ["OPENROUTER_API_KEY"],
            envKeys: ["OPENROUTER_API_KEY"]
        ) {
            return key
        }
        throw EchoLabServiceError(
            code: .misconfigured,
            message: "Missing OPENROUTER_API_KEY. Echo Studio AI is unavailable until configured."
        )
    }

    private static func sentenceModel() -> String {
        configuredValue(
            bundleKeys: ["ECHOLAB_SENTENCE_MODEL", "DUTCHLAB_SENTENCE_MODEL"],
            envKeys: ["ECHOLAB_SENTENCE_MODEL", "DUTCHLAB_SENTENCE_MODEL"]
        ) ?? defaultSentenceModel
    }

    private static func transcribeModel() -> String {
        configuredValue(
            bundleKeys: ["ECHOLAB_TRANSCRIBE_MODEL", "DUTCHLAB_TRANSCRIBE_MODEL"],
            envKeys: ["ECHOLAB_TRANSCRIBE_MODEL", "DUTCHLAB_TRANSCRIBE_MODEL"]
        ) ?? defaultTranscribeModel
    }

    private static func audioModel() -> String {
        configuredValue(
            bundleKeys: ["ECHOLAB_AUDIO_MODEL", "DUTCHLAB_AUDIO_MODEL"],
            envKeys: ["ECHOLAB_AUDIO_MODEL", "DUTCHLAB_AUDIO_MODEL"]
        ) ?? defaultAudioModel
    }

    private static func audioOutputVoice() -> String {
        configuredValue(
            bundleKeys: ["ECHOLAB_AUDIO_VOICE", "DUTCHLAB_AUDIO_VOICE"],
            envKeys: ["ECHOLAB_AUDIO_VOICE", "DUTCHLAB_AUDIO_VOICE"]
        ) ?? defaultAudioVoice
    }

    private static func audioOutputFormat() -> String {
        let raw = configuredValue(
            bundleKeys: ["ECHOLAB_AUDIO_FORMAT", "DUTCHLAB_AUDIO_FORMAT"],
            envKeys: ["ECHOLAB_AUDIO_FORMAT", "DUTCHLAB_AUDIO_FORMAT"]
        ) ?? defaultAudioFormat
        switch raw.lowercased() {
        case "pcm16", "wav", "mp3":
            return raw.lowercased()
        default:
            return defaultAudioFormat
        }
    }

    private static func normalizeGeneratedAudio(_ data: Data, format: String) -> (data: Data, fileExtension: String) {
        if format == "pcm16" {
            return (wavFromPCM16(data), "wav")
        }
        return (data, format)
    }

    private static func wavFromPCM16(_ pcmData: Data, sampleRate: UInt32 = 24_000, channels: UInt16 = 1) -> Data {
        let alignedPCMData: Data
        if pcmData.count % 2 == 0 {
            alignedPCMData = pcmData
        } else {
            alignedPCMData = Data(pcmData.dropLast())
        }

        let bitsPerSample: UInt16 = 16
        let blockAlign = channels * (bitsPerSample / 8)
        let byteRate = sampleRate * UInt32(blockAlign)
        let dataSize = UInt32(min(alignedPCMData.count, Int(UInt32.max)))
        let riffChunkSize = 36 + dataSize

        var wav = Data()
        wav.reserveCapacity(44 + Int(dataSize))

        wav.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // RIFF
        appendLE(riffChunkSize, to: &wav)
        wav.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // WAVE
        wav.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // fmt 
        appendLE(UInt32(16), to: &wav) // PCM header size
        appendLE(UInt16(1), to: &wav) // PCM format
        appendLE(channels, to: &wav)
        appendLE(sampleRate, to: &wav)
        appendLE(byteRate, to: &wav)
        appendLE(blockAlign, to: &wav)
        appendLE(bitsPerSample, to: &wav)
        wav.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // data
        appendLE(dataSize, to: &wav)
        wav.append(alignedPCMData.prefix(Int(dataSize)))

        return wav
    }

    private static func appendLE(_ value: UInt16, to data: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
    }

    private static func appendLE(_ value: UInt32, to data: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
    }

    private static func configuredValue(bundleKeys: [String], envKeys: [String]) -> String? {
        for key in envKeys {
            if let env = sanitizeConfiguredValue(ProcessInfo.processInfo.environment[key]) {
                return env
            }
        }
        for key in bundleKeys {
            let raw = Bundle.main.object(forInfoDictionaryKey: key) as? String
            if let value = sanitizeConfiguredValue(raw) {
                return value
            }
        }
        return nil
    }

    private static func sanitizeConfiguredValue(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("$("), trimmed.hasSuffix(")") {
            return nil
        }
        return trimmed
    }
}
