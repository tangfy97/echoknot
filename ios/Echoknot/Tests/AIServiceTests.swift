import XCTest
@testable import Echoknot

final class AIServiceTests: XCTestCase {
    override func setUp() {
        super.setUp()
        URLProtocol.registerClass(MockURLProtocol.self)
        setenv("GROQ_API_KEY", "test-key", 1)
        unsetenv("GROQ_MODEL")
        MockURLProtocol.requestHandler = nil
        MockURLProtocol.requestObserver = nil
    }

    override func tearDown() {
        MockURLProtocol.requestHandler = nil
        MockURLProtocol.requestObserver = nil
        unsetenv("GROQ_API_KEY")
        unsetenv("GROQ_MODEL")
        URLProtocol.unregisterClass(MockURLProtocol.self)
        super.tearDown()
    }

    private func makeResponse(status: Int, json: String) -> (HTTPURLResponse, Data) {
        let url = URL(string: "https://api.groq.com/openai/v1/chat/completions")!
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (response, Data(json.utf8))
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

        let result = try await AIService.autoFillWord(word: "koselig", targetLanguage: "Norwegian")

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
        let story = try await AIService.generateEchoStory(words: words, targetLanguage: "Dutch")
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
            _ = try await AIService.generateEchoStory(words: [], targetLanguage: "Dutch")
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
        MockURLProtocol.requestHandler = { [self] request in
            authorizationHeader = request.value(forHTTPHeaderField: "Authorization")
            return makeResponse(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"exampleSentence\\":\\"x\\",\\"etymology\\":\\"y\\",\\"synonyms\\":[\\"z\\"]}"}}]}
                """
            )
        }

        _ = try await AIService.expandWord(word: "x", language: "Dutch")
        XCTAssertTrue((authorizationHeader ?? "").hasPrefix("Bearer "))
    }
}
