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

    func testQwenProviderFallsBackToGroqWhenIPNotInChina() async throws {
        setenv("AI_PROVIDER", "qwen", 1)
        setenv("QWEN_API_KEY", "qwen-test-key", 1)
        setenv("AI_IP_COUNTRY_CODE_OVERRIDE", "US", 1)

        var requestedURL: URL?

        MockURLProtocol.requestHandler = { [self] request in
            requestedURL = request.url
            return makeResponse(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"exampleSentence\\":\\"x\\",\\"etymology\\":\\"y\\",\\"synonyms\\":[\\"z\\"]}"}}]}
                """,
                url: request.url ?? URL(string: "https://api.groq.com/openai/v1/chat/completions")!
            )
        }

        _ = try await AIService.expandWord(word: "x", language: "Dutch")
        XCTAssertEqual(requestedURL?.absoluteString, "https://api.groq.com/openai/v1/chat/completions")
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
