import XCTest
@testable import Echoknot

final class EchoLabAIServiceTests: XCTestCase {
    override func setUp() {
        super.setUp()
        URLProtocol.registerClass(MockURLProtocol.self)
        setenv("OPENROUTER_API_KEY", "openrouter-test-key", 1)
        unsetenv("OPENROUTER_BASE_URL")
        unsetenv("OPENROUTER_CHAT_COMPLETIONS_URL")
        unsetenv("ECHOLAB_ACCESS_CODE")
        unsetenv("ECHOLAB_SENTENCE_MODEL")
        unsetenv("ECHOLAB_TRANSCRIBE_MODEL")
        unsetenv("ECHOLAB_AUDIO_MODEL")
        unsetenv("ECHOLAB_AUDIO_VOICE")
        unsetenv("ECHOLAB_AUDIO_FORMAT")
        MockURLProtocol.requestHandler = nil
        MockURLProtocol.requestObserver = nil
    }

    override func tearDown() {
        MockURLProtocol.requestHandler = nil
        MockURLProtocol.requestObserver = nil
        unsetenv("OPENROUTER_API_KEY")
        unsetenv("OPENROUTER_BASE_URL")
        unsetenv("OPENROUTER_CHAT_COMPLETIONS_URL")
        unsetenv("ECHOLAB_ACCESS_CODE")
        unsetenv("ECHOLAB_SENTENCE_MODEL")
        unsetenv("ECHOLAB_TRANSCRIBE_MODEL")
        unsetenv("ECHOLAB_AUDIO_MODEL")
        unsetenv("ECHOLAB_AUDIO_VOICE")
        unsetenv("ECHOLAB_AUDIO_FORMAT")
        URLProtocol.unregisterClass(MockURLProtocol.self)
        super.tearDown()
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
        var buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let read = stream.read(&buffer, maxLength: buffer.count)
            if read <= 0 { break }
            data.append(buffer, count: read)
        }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    private func response(status: Int, json: String, url: URL) -> (HTTPURLResponse, Data) {
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (response, Data(json.utf8))
    }

    func testAccessCodeValidationUsesConfiguredCode() {
        setenv("ECHOLAB_ACCESS_CODE", "internal-123", 1)

        XCTAssertTrue(EchoLabAIService.isAccessCodeValid("internal-123"))
        XCTAssertTrue(EchoLabAIService.isAccessCodeValid(" internal-123 \n"))
        XCTAssertFalse(EchoLabAIService.isAccessCodeValid("wrong"))
    }

    func testMineFromTextUsesSentenceModelAndJSONSchema() async throws {
        setenv("ECHOLAB_SENTENCE_MODEL", "google/gemma-3n-e4b-it", 1)
        var bodyJSON: [String: Any]?
        var authHeader: String?

        MockURLProtocol.requestHandler = { [self] request in
            bodyJSON = requestJSONBody(request)
            authHeader = request.value(forHTTPHeaderField: "Authorization")
            return response(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"sentences\\":[{\\"dutch\\":\\"Dit is een korte zin.\\",\\"english\\":\\"This is a short sentence.\\"}]}"}}]}
                """,
                url: request.url ?? URL(string: "https://openrouter.ai/api/v1/chat/completions")!
            )
        }

        let sentences = try await EchoLabAIService.mineFromText(
            sourceText: "Korte brontekst.",
            sentenceCount: 5,
            cefr: .a2,
            topic: "business"
        )

        XCTAssertEqual(sentences.count, 1)
        XCTAssertEqual(sentences.first?.dutch, "Dit is een korte zin.")
        XCTAssertTrue((authHeader ?? "").hasPrefix("Bearer "))
        XCTAssertEqual(bodyJSON?["model"] as? String, "google/gemma-3n-e4b-it")
        XCTAssertEqual(bodyJSON?["user"] as? String, "echoknot-echo-studio")
        let provider = bodyJSON?["provider"] as? [String: Any]
        XCTAssertEqual(provider?["sort"] as? String, "price")
        XCTAssertNil(provider?["require_parameters"])
        let responseFormat = bodyJSON?["response_format"] as? [String: Any]
        XCTAssertEqual(responseFormat?["type"] as? String, "json_schema")
    }

    func testMineFromTextFiltersMalformedSentenceRows() async throws {
        MockURLProtocol.requestHandler = { [self] request in
            response(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"sentences\\":[{\\"dutch\\":\\"p\\",\\"english\\":\\"p\\"},{\\"dutch\\":\\"<p>Wij vergaderen morgen met het team.</p>\\",\\"english\\":\\"We have a team meeting tomorrow.\\"}]}"}}]}
                """,
                url: request.url ?? URL(string: "https://openrouter.ai/api/v1/chat/completions")!
            )
        }

        let sentences = try await EchoLabAIService.mineFromText(
            sourceText: "Brontekst",
            sentenceCount: 5,
            cefr: .a2,
            topic: "business"
        )

        XCTAssertEqual(sentences.count, 1)
        XCTAssertEqual(sentences.first?.dutch, "Wij vergaderen morgen met het team.")
    }

    func testTranscribeAudioSendsInputAudioPayload() async throws {
        let audioURL = FileManager.default.temporaryDirectory.appendingPathComponent("dutchlab-test.m4a")
        try Data([0x01, 0x02, 0x03, 0x04]).write(to: audioURL, options: .atomic)
        defer { try? FileManager.default.removeItem(at: audioURL) }

        var bodyJSON: [String: Any]?
        MockURLProtocol.requestHandler = { [self] request in
            bodyJSON = requestJSONBody(request)
            return response(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"transcript\\":\\"Goedemorgen allemaal.\\",\\"segments\\":[{\\"id\\":\\"s1\\",\\"text\\":\\"Goedemorgen allemaal.\\",\\"startSec\\":0.0,\\"endSec\\":1.9}]}"}}]}
                """,
                url: request.url ?? URL(string: "https://openrouter.ai/api/v1/chat/completions")!
            )
        }

        let transcript = try await EchoLabAIService.transcribeAudio(fileURL: audioURL)
        XCTAssertEqual(transcript.segments.count, 1)

        let messages = bodyJSON?["messages"] as? [[String: Any]]
        let content = messages?.first?["content"] as? [[String: Any]]
        let inputAudio = content?.dropFirst().first?["input_audio"] as? [String: Any]
        XCTAssertEqual(inputAudio?["format"] as? String, "m4a")
        XCTAssertFalse((inputAudio?["data"] as? String ?? "").isEmpty)
    }

    func testTranscribeAudioAcceptsTimestampStringSegments() async throws {
        let audioURL = FileManager.default.temporaryDirectory.appendingPathComponent("dutchlab-timestamp.wav")
        try Data([0x01, 0x02, 0x03, 0x04]).write(to: audioURL, options: .atomic)
        defer { try? FileManager.default.removeItem(at: audioURL) }

        MockURLProtocol.requestHandler = { [self] request in
            response(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"transcript\\":\\"Hallo allemaal.\\",\\"segments\\":[{\\"start\\":\\"00:00\\",\\"end\\":\\"00:03.5\\",\\"text\\":\\"Hallo allemaal.\\"}]}"}}]}
                """,
                url: request.url ?? URL(string: "https://openrouter.ai/api/v1/chat/completions")!
            )
        }

        let transcript = try await EchoLabAIService.transcribeAudio(fileURL: audioURL)
        XCTAssertEqual(transcript.transcript, "Hallo allemaal.")
        XCTAssertEqual(transcript.segments.count, 1)
        XCTAssertEqual(transcript.segments[0].id, "s1")
        XCTAssertEqual(transcript.segments[0].startSec, 0, accuracy: 0.001)
        XCTAssertEqual(transcript.segments[0].endSec, 3.5, accuracy: 0.001)
    }

    func testTranscribeAudioRejectsUnsupportedFormat() async {
        let audioURL = FileManager.default.temporaryDirectory.appendingPathComponent("dutchlab-unsupported.m4v")
        try? Data([0x01, 0x02, 0x03, 0x04]).write(to: audioURL, options: .atomic)
        defer { try? FileManager.default.removeItem(at: audioURL) }

        do {
            _ = try await EchoLabAIService.transcribeAudio(fileURL: audioURL)
            XCTFail("Expected unsupported format to fail")
        } catch let error as EchoLabServiceError {
            XCTAssertEqual(error.code, .invalidInput)
            XCTAssertTrue(error.message.contains("m4a, mp3, or wav"))
        } catch {
            XCTFail("Unexpected error type: \(error)")
        }
    }

    func testMineFromAudioMapsSelectedSegmentToClipRange() async throws {
        let audioURL = FileManager.default.temporaryDirectory.appendingPathComponent("dutchlab-map.mp3")
        try Data([0xA, 0xB, 0xC]).write(to: audioURL, options: .atomic)
        defer { try? FileManager.default.removeItem(at: audioURL) }

        var requestCount = 0
        MockURLProtocol.requestHandler = { [self] request in
            requestCount += 1
            if requestCount == 1 {
                return response(
                    status: 200,
                    json: """
                    {"choices":[{"message":{"content":"{\\"transcript\\":\\"Eerste zin. Tweede zin.\\",\\"segments\\":[{\\"id\\":\\"s1\\",\\"text\\":\\"Eerste zin.\\",\\"startSec\\":0.0,\\"endSec\\":1.0},{\\"id\\":\\"s2\\",\\"text\\":\\"Tweede zin.\\",\\"startSec\\":1.2,\\"endSec\\":2.6}]}"}}]}
                    """,
                    url: request.url ?? URL(string: "https://openrouter.ai/api/v1/chat/completions")!
                )
            }

            return response(
                status: 200,
                json: """
                {"choices":[{"message":{"content":"{\\"sentences\\":[{\\"segmentId\\":\\"s2\\",\\"dutch\\":\\"Tweede zin.\\",\\"english\\":\\"Second sentence.\\"}]}"}}]}
                """,
                url: request.url ?? URL(string: "https://openrouter.ai/api/v1/chat/completions")!
            )
        }

        let result = try await EchoLabAIService.mineFromAudio(
            fileURL: audioURL,
            sentenceCount: 5,
            cefr: .a2,
            topic: "news"
        )

        XCTAssertEqual(requestCount, 2)
        XCTAssertEqual(result.sentences.count, 1)
        XCTAssertEqual(result.sentences[0].clipStartSec ?? -1, 1.2, accuracy: 0.001)
        XCTAssertEqual(result.sentences[0].clipEndSec ?? -1, 2.6, accuracy: 0.001)
    }

    func testSynthesizeDutchAudioUsesStreamingAudioContract() async throws {
        setenv("ECHOLAB_AUDIO_MODEL", "openai/gpt-audio-mini", 1)
        setenv("ECHOLAB_AUDIO_FORMAT", "wav", 1)
        setenv("ECHOLAB_AUDIO_VOICE", "alloy", 1)

        let pcmChunkData = Data([0x00, 0x00, 0x10, 0x00, 0x20, 0x00, 0x30, 0x00])
        let chunk = pcmChunkData.base64EncodedString()
        var bodyJSON: [String: Any]?
        MockURLProtocol.requestHandler = { [self] request in
            bodyJSON = requestJSONBody(request)
            return response(
                status: 200,
                json: """
                data: {"choices":[{"delta":{"audio":{"data":"\(chunk)"}}}]}

                data: [DONE]

                """,
                url: request.url ?? URL(string: "https://openrouter.ai/api/v1/chat/completions")!
            )
        }

        let generated = try await EchoLabAIService.synthesizeDutchAudio(text: "Dit is een testzin.", speed: 1.0)
        XCTAssertEqual(generated.fileExtension, "wav")
        XCTAssertTrue(generated.data.starts(with: Data([0x52, 0x49, 0x46, 0x46])))
        XCTAssertEqual(generated.data.count, pcmChunkData.count + 44)
        XCTAssertEqual(generated.data.suffix(pcmChunkData.count), pcmChunkData)

        XCTAssertEqual(bodyJSON?["model"] as? String, "openai/gpt-audio-mini")
        XCTAssertEqual(bodyJSON?["stream"] as? Bool, true)
        XCTAssertEqual(bodyJSON?["modalities"] as? [String], ["text", "audio"])
        let audio = bodyJSON?["audio"] as? [String: Any]
        XCTAssertEqual(audio?["voice"] as? String, "alloy")
        XCTAssertEqual(audio?["format"] as? String, "pcm16")
        let provider = bodyJSON?["provider"] as? [String: Any]
        XCTAssertEqual(provider?["sort"] as? String, "price")
    }

    func testSynthesizeDutchAudioRetriesWithoutProviderOnEndpointParameterMismatch() async throws {
        var requestBodies: [[String: Any]] = []
        let pcmChunkData = Data([0x00, 0x00, 0x10, 0x00])
        let chunk = pcmChunkData.base64EncodedString()

        MockURLProtocol.requestHandler = { [self] request in
            if let json = requestJSONBody(request) {
                requestBodies.append(json)
            }

            if requestBodies.count == 1 {
                return response(
                    status: 400,
                    json: """
                    {"error":{"message":"No endpoints found that can handle the requested parameters."}}
                    """,
                    url: request.url ?? URL(string: "https://openrouter.ai/api/v1/chat/completions")!
                )
            }

            return response(
                status: 200,
                json: """
                data: {"choices":[{"delta":{"audio":{"data":"\(chunk)"}}}]}

                data: [DONE]

                """,
                url: request.url ?? URL(string: "https://openrouter.ai/api/v1/chat/completions")!
            )
        }

        let generated = try await EchoLabAIService.synthesizeDutchAudio(text: "Dit is een testzin.", speed: 1.0)
        XCTAssertTrue(generated.data.starts(with: Data([0x52, 0x49, 0x46, 0x46])))
        XCTAssertEqual(generated.data.suffix(pcmChunkData.count), pcmChunkData)
        XCTAssertEqual(requestBodies.count, 2)

        let firstProvider = requestBodies[0]["provider"] as? [String: Any]
        XCTAssertEqual(firstProvider?["sort"] as? String, "price")
        XCTAssertNotNil(firstProvider)
        let secondProvider = requestBodies[1]["provider"] as? [String: Any]
        XCTAssertNil(secondProvider?["sort"])
    }

    func testSynthesizeDutchAudioDecodesSplitBase64Chunks() async throws {
        let expectedPCMData = Data([0x01, 0x02, 0x03, 0x04, 0x05, 0x06])
        let fullBase64 = expectedPCMData.base64EncodedString()

        var firstChunk = fullBase64
        var secondChunk = ""
        for splitOffset in 1..<fullBase64.count {
            let splitIndex = fullBase64.index(fullBase64.startIndex, offsetBy: splitOffset)
            let candidateA = String(fullBase64[..<splitIndex])
            let candidateB = String(fullBase64[splitIndex...])
            let aDecodes = Data(base64Encoded: candidateA, options: [.ignoreUnknownCharacters]) != nil
            let bDecodes = Data(base64Encoded: candidateB, options: [.ignoreUnknownCharacters]) != nil
            if !aDecodes || !bDecodes {
                firstChunk = candidateA
                secondChunk = candidateB
                break
            }
        }
        if secondChunk.isEmpty {
            secondChunk = String(fullBase64.suffix(max(1, fullBase64.count / 2)))
            firstChunk = String(fullBase64.dropLast(secondChunk.count))
        }

        MockURLProtocol.requestHandler = { [self] request in
            return response(
                status: 200,
                json: """
                data: {"choices":[{"delta":{"audio":{"data":"\(firstChunk)"}}}]}
                data: {"choices":[{"delta":{"audio":{"data":"\(secondChunk)"}}}]}
                data: [DONE]

                """,
                url: request.url ?? URL(string: "https://openrouter.ai/api/v1/chat/completions")!
            )
        }

        let generated = try await EchoLabAIService.synthesizeDutchAudio(text: "Dit is een testzin.", speed: 1.0)
        XCTAssertTrue(generated.data.starts(with: Data([0x52, 0x49, 0x46, 0x46])))
        XCTAssertEqual(generated.data.suffix(expectedPCMData.count), expectedPCMData)
    }
}
