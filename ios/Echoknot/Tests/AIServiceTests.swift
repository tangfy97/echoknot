import XCTest
@testable import Echoknot

final class AIServiceTests: XCTestCase {
    override func setUp() {
        super.setUp()
        URLProtocol.registerClass(MockURLProtocol.self)
        unsetenv("AI_PROVIDER")
        setenv("GROQ_API_KEY", "test-key", 1)
        unsetenv("GROQ_MODEL")
        unsetenv("GROQ_CHAT_COMPLETIONS_URL")
        unsetenv("QWEN_API_KEY")
        unsetenv("QWEN_MODEL")
        unsetenv("QWEN_BASE_URL")
        unsetenv("QWEN_CHAT_COMPLETIONS_URL")
        unsetenv("DASHSCOPE_API_KEY")
        unsetenv("AI_IP_COUNTRY_CODE_OVERRIDE")
        MockURLProtocol.requestHandler = nil
        MockURLProtocol.requestObserver = nil
    }

    override func tearDown() {
        MockURLProtocol.requestHandler = nil
        MockURLProtocol.requestObserver = nil
        unsetenv("AI_PROVIDER")
        unsetenv("GROQ_API_KEY")
        unsetenv("GROQ_MODEL")
        unsetenv("GROQ_CHAT_COMPLETIONS_URL")
        unsetenv("QWEN_API_KEY")
        unsetenv("QWEN_MODEL")
        unsetenv("QWEN_BASE_URL")
        unsetenv("QWEN_CHAT_COMPLETIONS_URL")
        unsetenv("DASHSCOPE_API_KEY")
        unsetenv("AI_IP_COUNTRY_CODE_OVERRIDE")
        URLProtocol.unregisterClass(MockURLProtocol.self)
        super.tearDown()
    }

    private func makeResponse(status: Int, json: String, url: URL = URL(string: "https://api.groq.com/openai/v1/chat/completions")!) -> (HTTPURLResponse, Data) {
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (response, Data(json.utf8))
    }

    private func requestJSONBody(_ request: URLRequest) -> [String: Any]? {
        if let body = request.httpBody {
            return (try? JSONSerialization.jsonObject(with: body)) as? [String: Any]
        }

        guard let stream = request.httpBodyStream else {
            return nil
        }

        stream.open()
        defer { stream.close() }

        var data = Data()
        let bufferSize = 1024
        var buffer = [UInt8](repeating: 0, count: bufferSize)
        while stream.hasBytesAvailable {
            let read = stream.read(&buffer, maxLength: bufferSize)
            if read < 0 { break }
            if read == 0 { break }
            data.append(buffer, count: read)
        }

        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    private func requestPrompt(_ request: URLRequest) -> String? {
        guard let json = requestJSONBody(request),
              let messages = json["messages"] as? [[String: Any]],
              let first = messages.first,
              let content = first["content"] as? String else {
            return nil
        }
        return content
    }

    func testAutoFillWordParsesEmbeddedJSONContent() async throws {
        MockURLProtocol.requestHandler = { [self] _ in
            makeResponse(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"Here is your JSON:\\n{\\"translation\\":\\"cozy\\",\\"sampleUsage\\":\\"Det er koselig her.\\",\\"sampleUsageTranslation\\":\\"It is cozy here.\\",\\"etymology\\":\\"Unknown\\",\\"synonyms\\":[\\"hyggelig\\",\\"trivelig\\"]}\\nThanks!"}}]}
                """
            )
        }

        let result = try await AIService.autoFillWord(
            word: "koselig",
            targetLanguage: "Norwegian",
            learnerLocale: .en,
            proficiencyLevel: .beginnerA2
        )

        XCTAssertEqual(result.translation, "cozy")
        XCTAssertEqual(result.sampleUsage, "Det er koselig her.")
        XCTAssertEqual(result.synonyms, ["hyggelig", "trivelig"])
    }

    func testExpandWordParsesJSONResult() async throws {
        MockURLProtocol.requestHandler = { [self] _ in
            makeResponse(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"exampleSentence\\":\\"Det er koselig i stua.\\",\\"etymology\\":\\"Old Norse\\",\\"synonyms\\":[\\"hyggelig\\"]}"}}]}
                """
            )
        }

        let expansion = try await AIService.expandWord(word: "koselig", language: "Norwegian")

        XCTAssertEqual(expansion.exampleSentence, "Det er koselig i stua.")
        XCTAssertEqual(expansion.etymology, "Old Norse")
        XCTAssertEqual(expansion.synonyms, ["hyggelig"])
    }

    func testRefreshWordDetailsParsesLanguageAwarePayload() async throws {
        MockURLProtocol.requestHandler = { [self] _ in
            makeResponse(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"translation\\":\\"table\\",\\"sampleUsage\\":\\"De tafel staat klaar.\\",\\"sampleUsageTranslation\\":\\"The table is ready.\\",\\"exampleSentence\\":\\"De tafel staat klaar.\\",\\"exampleClauses\\":[\\"aan tafel\\",\\"onder de tafel\\"],\\"etymology\\":\\"Middle Dutch\\",\\"synonyms\\":[\\"bureau\\"],\\"grammar\\":{\\"partOfSpeech\\":\\"noun\\",\\"article\\":\\"de\\",\\"pluralForm\\":\\"tafels\\",\\"paradigm\\":[{\\"label\\":\\"singular\\",\\"value\\":\\"tafel\\"},{\\"label\\":\\"plural\\",\\"value\\":\\"tafels\\"}],\\"notes\\":[{\\"label\\":\\"usage\\",\\"value\\":\\"common home object\\"}]}}"}}]}
                """
            )
        }

        let result = try await AIService.refreshWordDetails(
            word: "tafel",
            language: "Dutch",
            learnerLocale: .en,
            proficiencyLevel: .beginnerA2
        )

        XCTAssertEqual(result.translation, "table")
        XCTAssertEqual(result.exampleClauses, ["aan tafel", "onder de tafel"])
        XCTAssertEqual(result.grammar?.article, "de")
        XCTAssertEqual(result.grammar?.headlineInfo, "")
        XCTAssertEqual(result.grammar?.paradigm.first?.label, "singular")
        XCTAssertEqual(result.grammar?.notes.first?.value, "common home object")
    }

    func testRefreshWordDetailsToleratesFlexiblePartOfSpeechLabels() async throws {
        MockURLProtocol.requestHandler = { [self] _ in
            makeResponse(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"translation\\":\\"turn around\\",\\"sampleUsage\\":\\"Turn around now.\\",\\"sampleUsageTranslation\\":\\"Turn around now.\\",\\"exampleSentence\\":\\"Turn around now.\\",\\"exampleClauses\\":[\\"turn around slowly\\"],\\"etymology\\":\\"Unknown\\",\\"synonyms\\":[\\"spin\\"],\\"grammar\\":{\\"partOfSpeech\\":\\"Expression\\",\\"notes\\":[{\\"label\\":\\"pattern\\",\\"value\\":\\"common spoken command\\"}]}}"}}]}
                """
            )
        }

        let result = try await AIService.refreshWordDetails(
            word: "turn around",
            language: "English",
            learnerLocale: .en,
            proficiencyLevel: .beginnerA2
        )

        XCTAssertEqual(result.grammar?.partOfSpeech, .phrase)
        XCTAssertEqual(result.grammar?.notes.first?.label, "pattern")
    }

    func testRefreshWordDetailsPreservesCommonNonCorePartOfSpeechLabels() async throws {
        MockURLProtocol.requestHandler = { [self] _ in
            makeResponse(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"translation\\":\\"however\\",\\"sampleUsage\\":\\"However, it still works.\\",\\"sampleUsageTranslation\\":\\"然而，它仍然有效。\\",\\"exampleSentence\\":\\"However, it still works.\\",\\"exampleClauses\\":[\\"however you like\\"],\\"etymology\\":\\"Unknown\\",\\"synonyms\\":[\\"nevertheless\\"],\\"grammar\\":{\\"partOfSpeech\\":\\"adverb\\",\\"notes\\":[{\\"label\\":\\"usage\\",\\"value\\":\\"sentence adverb\\"}]}}"}}]}
                """
            )
        }

        let result = try await AIService.refreshWordDetails(
            word: "however",
            language: "English",
            learnerLocale: .en,
            proficiencyLevel: .beginnerA2
        )

        XCTAssertEqual(result.grammar?.partOfSpeech, .adverb)
        XCTAssertEqual(result.grammar?.notes.first?.value, "sentence adverb")
    }

    func testRefreshWordDetailsNormalizesDeterminerAndPrepositionLabels() async throws {
        let responses = [
            """
            {"choices":[{"message":{"content":"{\\"translation\\":\\"this\\",\\"sampleUsage\\":\\"This works.\\",\\"sampleUsageTranslation\\":\\"这能用。\\",\\"exampleSentence\\":\\"This works.\\",\\"exampleClauses\\":[],\\"etymology\\":\\"Unknown\\",\\"synonyms\\":[],\\"grammar\\":{\\"partOfSpeech\\":\\"article\\",\\"headlineInfo\\":\\"demonstrative determiner\\"}}"}}]}
            """,
            """
            {"choices":[{"message":{"content":"{\\"translation\\":\\"under\\",\\"sampleUsage\\":\\"The bag is under the table.\\",\\"sampleUsageTranslation\\":\\"包在桌子下面。\\",\\"exampleSentence\\":\\"The bag is under the table.\\",\\"exampleClauses\\":[],\\"etymology\\":\\"Unknown\\",\\"synonyms\\":[],\\"grammar\\":{\\"partOfSpeech\\":\\"adposition\\",\\"headlineInfo\\":\\"takes an object\\"}}"}}]}
            """
        ]
        var nextIndex = 0

        MockURLProtocol.requestHandler = { [self] _ in
            defer { nextIndex += 1 }
            return makeResponse(status: 200, json: responses[nextIndex])
        }

        let determiner = try await AIService.refreshWordDetails(
            word: "this",
            language: "English",
            learnerLocale: .en,
            proficiencyLevel: .beginnerA2
        )
        let preposition = try await AIService.refreshWordDetails(
            word: "under",
            language: "English",
            learnerLocale: .en,
            proficiencyLevel: .beginnerA2
        )

        XCTAssertEqual(determiner.grammar?.partOfSpeech, .determiner)
        XCTAssertEqual(preposition.grammar?.partOfSpeech, .preposition)
    }

    func testRefreshWordDetailsChinesePromptRequestsScriptsAndReadings() async throws {
        var capturedPrompt = ""
        MockURLProtocol.requestObserver = { [self] request in
            capturedPrompt = requestPrompt(request) ?? ""
        }
        MockURLProtocol.requestHandler = { [self] _ in
            makeResponse(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"translation\\":\\"thank you\\",\\"sampleUsage\\":\\"谢谢你。\\",\\"sampleUsageTranslation\\":\\"Thank you.\\",\\"exampleSentence\\":\\"谢谢你。\\",\\"exampleClauses\\":[],\\"etymology\\":\\"Unknown\\",\\"synonyms\\":[],\\"grammar\\":{\\"headlineInfo\\":\\"common spoken phrase\\",\\"briefHint\\":\\"Used in everyday speech.\\",\\"notes\\":[{\\"label\\":\\"Simplified\\",\\"value\\":\\"谢谢\\"},{\\"label\\":\\"Traditional\\",\\"value\\":\\"謝謝\\"},{\\"label\\":\\"Pinyin\\",\\"value\\":\\"xie xie\\"},{\\"label\\":\\"Zhuyin\\",\\"value\\":\\"ㄒㄧㄝˋ ㄒㄧㄝˋ\\"}]}}"}}]}
                """
            )
        }

        _ = try await AIService.refreshWordDetails(
            word: "谢谢",
            language: "Chinese",
            learnerLocale: .en,
            proficiencyLevel: .beginnerA2
        )

        XCTAssertTrue(capturedPrompt.contains("Chinese profile"))
        XCTAssertTrue(capturedPrompt.contains("Simplified"))
        XCTAssertTrue(capturedPrompt.contains("Traditional"))
        XCTAssertTrue(capturedPrompt.contains("Pinyin"))
        XCTAssertTrue(capturedPrompt.contains("Zhuyin"))
        XCTAssertTrue(capturedPrompt.contains("\"headlineInfo\""))
        XCTAssertTrue(capturedPrompt.contains("\"briefHint\""))
    }

    func testAutoFillWordUsesDutchSpecializedGrammarProfile() async throws {
        var capturedPrompt = ""
        MockURLProtocol.requestObserver = { [self] request in
            capturedPrompt = requestPrompt(request) ?? ""
        }
        MockURLProtocol.requestHandler = { [self] _ in
            makeResponse(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"translation\\":\\"table\\",\\"sampleUsage\\":\\"De tafel staat klaar.\\",\\"sampleUsageTranslation\\":\\"The table is ready.\\",\\"etymology\\":\\"Unknown\\",\\"synonyms\\":[],\\"grammar\\":{\\"partOfSpeech\\":\\"noun\\",\\"article\\":\\"de\\",\\"headlineInfo\\":\\"de noun\\"}}"}}]}
                """
            )
        }

        _ = try await AIService.autoFillWord(
            word: "tafel",
            targetLanguage: "Dutch",
            learnerLocale: .en,
            proficiencyLevel: .beginnerA2
        )

        XCTAssertTrue(capturedPrompt.contains("Dutch profile"))
        XCTAssertTrue(capturedPrompt.contains("article de or het"))
        XCTAssertTrue(capturedPrompt.contains("singular, plural, diminutive"))
        XCTAssertTrue(capturedPrompt.contains("\"headlineInfo\""))
    }

    func testAutoFillWordPromptAllowsExpandedPartOfSpeechValues() async throws {
        var capturedPrompt = ""
        MockURLProtocol.requestObserver = { [self] request in
            capturedPrompt = requestPrompt(request) ?? ""
        }
        MockURLProtocol.requestHandler = { [self] _ in
            makeResponse(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"translation\\":\\"quickly\\",\\"sampleUsage\\":\\"Run quickly.\\",\\"sampleUsageTranslation\\":\\"快速跑。\\",\\"etymology\\":\\"Unknown\\",\\"synonyms\\":[],\\"grammar\\":{\\"partOfSpeech\\":\\"adverb\\"}}"}}]}
                """
            )
        }

        _ = try await AIService.autoFillWord(
            word: "quickly",
            targetLanguage: "English",
            learnerLocale: .en,
            proficiencyLevel: .beginnerA2
        )

        XCTAssertTrue(capturedPrompt.contains("adverb|pronoun|preposition|conjunction|determiner|interjection|numeral|particle"))
    }

    func testGenerateEchoStoryReturnsModelText() async throws {
        MockURLProtocol.requestHandler = { [self] _ in
            makeResponse(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"Story in Dutch\\n\\nEnglish: Story in English"}}]}
                """
            )
        }

        let words = [
            TestFixtures.word(word: "gezellig", language: "Dutch", createdAt: 10),
            TestFixtures.word(word: "fietsen", language: "Dutch", createdAt: 9),
            TestFixtures.word(word: "gracht", language: "Dutch", createdAt: 8)
        ]
        let story = try await AIService.generateEchoStory(
            words: words,
            targetLanguage: "Dutch",
            learnerLocale: .en,
            proficiencyLevel: .intermediateB1B2,
            sentenceLimit: 5
        )
        XCTAssertTrue(story.contains("English:"))
    }

    func testQuotaErrorsAreNormalized() async {
        MockURLProtocol.requestHandler = { [self] _ in
            makeResponse(
                status: 429,
                json: """
                {"error":{"message":"rate limit reached","type":"too_many_requests","code":"429"}}
                """
            )
        }

        do {
            _ = try await AIService.expandWord(word: "koselig", language: "Norwegian")
            XCTFail("Expected failure")
        } catch {
            XCTAssertTrue(AIService.isQuotaExceededError(error))
            let serviceError = error as? AIServiceError
            XCTAssertEqual(serviceError?.code, .quotaExceeded)
        }
    }

    func testNetworkErrorsAreMappedToFriendlyMessage() async {
        MockURLProtocol.requestHandler = { _ in
            throw URLError(.notConnectedToInternet)
        }

        do {
            _ = try await AIService.generateEchoStory(
                words: [],
                targetLanguage: "Dutch",
                learnerLocale: .en,
                proficiencyLevel: .advancedC1,
                sentenceLimit: 5
            )
            XCTFail("Expected failure")
        } catch {
            let serviceError = error as? AIServiceError
            XCTAssertEqual(serviceError?.code, .upstream)
            XCTAssertTrue(serviceError?.message.contains("Network request blocked") == true)
        }
    }

    func testRequestUsesConfiguredModelWhenProvided() async throws {
        setenv("GROQ_MODEL", "llama-test-model", 1)
        var authorizationHeader: String?
        var requestModel: String?
        MockURLProtocol.requestHandler = { [self] request in
            authorizationHeader = request.value(forHTTPHeaderField: "Authorization")
            if let json = requestJSONBody(request) {
                requestModel = json["model"] as? String
            }
            return makeResponse(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"exampleSentence\\":\\"x\\",\\"etymology\\":\\"y\\",\\"synonyms\\":[\\"z\\"]}"}}]}
                """
            )
        }

        _ = try await AIService.expandWord(word: "x", language: "Dutch")
        XCTAssertTrue((authorizationHeader ?? "").hasPrefix("Bearer "))
        XCTAssertEqual(requestModel, "llama-test-model")
    }

    func testQwenProviderUsesDashScopeChinaEndpointAndModel() async throws {
        setenv("AI_PROVIDER", "qwen", 1)
        setenv("QWEN_API_KEY", "qwen-test-key", 1)
        setenv("QWEN_MODEL", "qwen3.5-plus", 1)
        setenv("QWEN_BASE_URL", "https://dashscope.aliyuncs.com/compatible-mode/v1", 1)
        setenv("AI_IP_COUNTRY_CODE_OVERRIDE", "CN", 1)

        var requestedURL: URL?
        var authorizationHeader: String?
        var requestModel: String?

        MockURLProtocol.requestHandler = { [self] request in
            requestedURL = request.url
            authorizationHeader = request.value(forHTTPHeaderField: "Authorization")
            if let json = requestJSONBody(request) {
                requestModel = json["model"] as? String
            }

            return makeResponse(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"exampleSentence\\":\\"x\\",\\"etymology\\":\\"y\\",\\"synonyms\\":[\\"z\\"]}"}}]}
                """,
                url: request.url ?? URL(string: "https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions")!
            )
        }

        _ = try await AIService.expandWord(word: "x", language: "Chinese")

        XCTAssertEqual(requestedURL?.absoluteString, "https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions")
        XCTAssertTrue((authorizationHeader ?? "").hasPrefix("Bearer "))
        XCTAssertEqual(requestModel, "qwen3.5-plus")
    }

    func testQwenProviderUsesConfiguredEndpointOutsideChina() async throws {
        setenv("AI_PROVIDER", "qwen", 1)
        setenv("QWEN_API_KEY", "qwen-test-key", 1)
        setenv("QWEN_BASE_URL", "https://workspace.eu-central-1.maas.aliyuncs.com/compatible-mode/v1", 1)
        setenv("AI_IP_COUNTRY_CODE_OVERRIDE", "US", 1)

        var requestedURL: URL?

        MockURLProtocol.requestHandler = { [self] request in
            requestedURL = request.url
            return makeResponse(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"exampleSentence\\":\\"x\\",\\"etymology\\":\\"y\\",\\"synonyms\\":[\\"z\\"]}"}}]}
                """,
                url: request.url ?? URL(string: "https://workspace.eu-central-1.maas.aliyuncs.com/compatible-mode/v1/chat/completions")!
            )
        }

        _ = try await AIService.expandWord(word: "x", language: "Dutch")
        XCTAssertEqual(
            requestedURL?.absoluteString,
            "https://workspace.eu-central-1.maas.aliyuncs.com/compatible-mode/v1/chat/completions"
        )
    }

    func testOutsideChinaGroqQuotaFallsBackToQwenInternational() async throws {
        setenv("AI_PROVIDER", "groq", 1)
        setenv("QWEN_API_KEY", "qwen-test-key", 1)
        setenv("AI_IP_COUNTRY_CODE_OVERRIDE", "US", 1)

        var requestedURLs: [String] = []

        MockURLProtocol.requestObserver = { request in
            requestedURLs.append(request.url?.absoluteString ?? "")
        }
        MockURLProtocol.requestHandler = { [self] request in
            let url = request.url?.absoluteString ?? ""
            if url.contains("api.groq.com/openai/v1/chat/completions") {
                return makeResponse(
                    status: 429,
                    json: """
                    {"error":{"message":"insufficient credits","type":"insufficient_quota","code":"429"}}
                    """,
                    url: request.url ?? URL(string: "https://api.groq.com/openai/v1/chat/completions")!
                )
            }

            if url.contains("dashscope-intl.aliyuncs.com/compatible-mode/v1/chat/completions") {
                return makeResponse(
                    status: 200,
                    json: """
                    {"choices":[{"message":{"content":"{\\"exampleSentence\\":\\"Het is gezellig.\\",\\"etymology\\":\\"Unknown\\",\\"synonyms\\":[\\"knus\\"]}"}}]}
                    """,
                    url: request.url ?? URL(string: "https://dashscope-intl.aliyuncs.com/compatible-mode/v1/chat/completions")!
                )
            }

            XCTFail("Unexpected URL called: \(url)")
            return makeResponse(
                status: 500,
                json: "{\"error\":{\"message\":\"unexpected\"}}",
                url: request.url ?? URL(string: "https://api.groq.com/openai/v1/chat/completions")!
            )
        }

        let expansion = try await AIService.expandWord(word: "gezellig", language: "Dutch")

        XCTAssertEqual(expansion.exampleSentence, "Het is gezellig.")
        XCTAssertEqual(requestedURLs.count, 2)
        XCTAssertEqual(requestedURLs[0], "https://api.groq.com/openai/v1/chat/completions")
        XCTAssertEqual(requestedURLs[1], "https://dashscope-intl.aliyuncs.com/compatible-mode/v1/chat/completions")
    }

    func testOutsideChinaGroqBadRequestDoesNotFallbackToQwen() async {
        setenv("AI_PROVIDER", "groq", 1)
        setenv("QWEN_API_KEY", "qwen-test-key", 1)
        setenv("AI_IP_COUNTRY_CODE_OVERRIDE", "US", 1)

        var requestCount = 0
        MockURLProtocol.requestObserver = { _ in
            requestCount += 1
        }
        MockURLProtocol.requestHandler = { [self] request in
            makeResponse(
                status: 400,
                json: """
                {"error":{"message":"invalid request payload","type":"invalid_request_error","code":"400"}}
                """,
                url: request.url ?? URL(string: "https://api.groq.com/openai/v1/chat/completions")!
            )
        }

        do {
            _ = try await AIService.expandWord(word: "x", language: "Dutch")
            XCTFail("Expected failure")
        } catch {
            XCTAssertFalse(AIService.isQuotaExceededError(error))
            XCTAssertEqual(requestCount, 1)
        }
    }
}
