import XCTest
@testable import Echoknot

final class EchoknotAPIClientTests: XCTestCase {
    private let baseURL = URL(string: "https://api.echoknot.test/v1")!
    private var tokenRequests: [Bool] = []

    override func setUp() {
        super.setUp()
        MockURLProtocol.requestHandler = nil
        MockURLProtocol.requestObserver = nil
        tokenRequests = []
    }

    override func tearDown() {
        MockURLProtocol.requestHandler = nil
        MockURLProtocol.requestObserver = nil
        super.tearDown()
    }

    private func makeClient(appCheck: String? = "app-check", entitlement: PremiumProof? = nil) -> EchoknotAPIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return EchoknotAPIClient(
            baseURL: baseURL,
            session: URLSession(configuration: configuration),
            idToken: { [weak self] forceRefresh in
                await MainActor.run { self?.tokenRequests.append(forceRefresh) }
                return forceRefresh ? "fresh-token" : "cached-token"
            },
            appCheckToken: { appCheck },
            entitlement: { entitlement },
            timeZone: { "Europe/Oslo" }
        )
    }

    private func respond(_ status: Int, _ json: String, url: URL) -> (HTTPURLResponse, Data) {
        (HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!, Data(json.utf8))
    }

    private static func body(of request: URLRequest) -> [String: Any]? {
        guard let stream = request.httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    private static let quotaJSON = #""quota":{"tier":"free","enrich":{"used":1,"limit":30,"remaining":29},"echo":{"used":0,"limit":10,"remaining":10}}"#

    func testEnrichSendsStructuredInputAndHeaders() async throws {
        var captured: URLRequest?
        var capturedBody: [String: Any]?
        MockURLProtocol.requestHandler = { [self] request in
            captured = request
            capturedBody = Self.body(of: request)
            return respond(200, #"{"result":{"translation":"bicycle","sampleUsage":"Ik fiets.","exampleClauses":["op de fiets"],"synonyms":["rijwiel"],"grammar":{"partOfSpeech":"noun","article":"de"}},"# + Self.quotaJSON + "}", url: request.url!)
        }

        let (result, quota) = try await makeClient(entitlement: PremiumProof(transaction: "signed-jws", renewal: "renewal-jws"))
            .enrich(word: "fiets", language: .dutch, learner: .simplifiedChinese, level: .intermediateB1B2)

        XCTAssertEqual(captured?.url?.absoluteString, "https://api.echoknot.test/v1/enrich")
        XCTAssertEqual(captured?.httpMethod, "POST")
        XCTAssertEqual(captured?.value(forHTTPHeaderField: "Authorization"), "Bearer cached-token")
        XCTAssertEqual(captured?.value(forHTTPHeaderField: "X-Firebase-AppCheck"), "app-check")
        XCTAssertEqual(captured?.value(forHTTPHeaderField: "X-Echoknot-Entitlement"), "signed-jws")
        XCTAssertEqual(captured?.value(forHTTPHeaderField: "X-Echoknot-Renewal"), "renewal-jws")
        XCTAssertEqual(captured?.value(forHTTPHeaderField: "X-Echoknot-Time-Zone"), "Europe/Oslo")
        XCTAssertEqual(capturedBody?["word"] as? String, "fiets")
        XCTAssertEqual(capturedBody?["language"] as? String, "Dutch")
        XCTAssertEqual(capturedBody?["learnerLocale"] as? String, "zh-CN")
        XCTAssertEqual(capturedBody?["level"] as? String, "intermediateB1B2")
        XCTAssertNil(capturedBody?["prompt"])

        XCTAssertEqual(result.translation, "bicycle")
        XCTAssertEqual(result.grammar?.partOfSpeech, .noun)
        XCTAssertEqual(result.sampleUsage, "Ik fiets.")
        XCTAssertEqual(result.exampleClauses, ["op de fiets"])
        XCTAssertEqual(quota?.enrich.remaining, 29)
    }

    func testSpeakSendsTextAndVoiceAndDecodesAudioWithMarks() async throws {
        var captured: URLRequest?
        var capturedBody: [String: Any]?
        MockURLProtocol.requestHandler = { [self] request in
            captured = request
            capturedBody = Self.body(of: request)
            let audio = Data("mp3".utf8).base64EncodedString()
            return respond(200, #"{"audio":"\#(audio)","marks":[[50,0,3],[400,4,6],[9]]}"#, url: request.url!)
        }

        let spoken = try await makeClient().speak(text: "Het regent.", voice: "nl-NL-FennaNeural")

        XCTAssertEqual(captured?.url?.absoluteString, "https://api.echoknot.test/v1/speak")
        XCTAssertEqual(capturedBody?["text"] as? String, "Het regent.")
        XCTAssertEqual(capturedBody?["voice"] as? String, "nl-NL-FennaNeural")
        XCTAssertEqual(spoken.audio, Data("mp3".utf8))
        XCTAssertEqual(spoken.marks, [
            SpokenAudio.Mark(start: 0.05, range: NSRange(location: 0, length: 3)),
            SpokenAudio.Mark(start: 0.4, range: NSRange(location: 4, length: 6)),
        ])
    }

    func testMissingAppCheckAndEntitlementLeaveHeadersOut() async throws {
        var captured: URLRequest?
        MockURLProtocol.requestHandler = { [self] request in
            captured = request
            return respond(200, "{" + Self.quotaJSON + "}", url: request.url!)
        }

        _ = try await makeClient(appCheck: nil).fetchQuota()

        XCTAssertEqual(captured?.httpMethod, "GET")
        XCTAssertNil(captured?.value(forHTTPHeaderField: "X-Firebase-AppCheck"))
        XCTAssertNil(captured?.value(forHTTPHeaderField: "X-Echoknot-Entitlement"))
    }

    func testEchoDecodesStoryAndTranslation() async throws {
        MockURLProtocol.requestHandler = { [self] request in
            respond(200, #"{"result":{"story":"Het regent.","translation":"It rains."}}"#, url: request.url!)
        }

        let (result, quota) = try await makeClient()
            .generateEcho(words: ["regen", "fiets", "station"], language: .dutch, learner: .english, level: .beginnerA2, sentences: 5)

        XCTAssertEqual(result, EchoResult(story: "Het regent.", translation: "It rains."))
        XCTAssertNil(quota)
    }

    func testPracticeAndCheckSendTheirInputAndDecode() async throws {
        var bodies: [String: [String: Any]] = [:]
        MockURLProtocol.requestHandler = { [self] request in
            bodies[request.url!.lastPathComponent] = Self.body(of: request)
            if request.url!.lastPathComponent == "practice" {
                return respond(200, #"{"result":{"items":[{"word":"fiets","sentence":"Ik neem ___.","answer":"de fiets","hint":"我骑车。"}]},"quota":{"tier":"premium","enrich":{"used":0,"limit":200,"remaining":200},"echo":{"used":0,"limit":30,"remaining":30},"practice":{"used":1,"limit":30,"remaining":29}}}"#, url: request.url!)
            }
            return respond(200, #"{"result":{"verdict":"fixed","corrected":"Het is gezellig.","changes":[{"from":"Het gezellig","to":"Het is gezellig","why":"动词"}],"wordUse":"good","wordNote":"","translation":"很温馨。"}}"#, url: request.url!)
        }
        let client = makeClient()

        let (practice, quota) = try await client.practice(words: ["fiets"], language: .dutch, learner: .simplifiedChinese, level: .beginnerA2)
        let (check, _) = try await client.check(word: "gezellig", sentence: "Het gezellig.", language: .dutch, learner: .simplifiedChinese, level: .beginnerA2)

        XCTAssertEqual(practice.items.first?.answer, "de fiets")
        XCTAssertEqual(quota?.practice?.remaining, 29)
        XCTAssertEqual(bodies["practice"]?["words"] as? [String], ["fiets"])
        XCTAssertEqual(check.verdict, .fixed)
        XCTAssertEqual(check.changes.first?.why, "动词")
        XCTAssertEqual(bodies["check"]?["sentence"] as? String, "Het gezellig.")
        XCTAssertEqual(bodies["check"]?["word"] as? String, "gezellig")
    }

    func testUnauthorizedRetriesOnceWithAFreshToken() async throws {
        var authorizations: [String?] = []
        MockURLProtocol.requestHandler = { [self] request in
            authorizations.append(request.value(forHTTPHeaderField: "Authorization"))
            if authorizations.count == 1 {
                return respond(401, #"{"error":{"code":"unauthorized","message":"expired"}}"#, url: request.url!)
            }
            return respond(200, "{" + Self.quotaJSON + "}", url: request.url!)
        }

        _ = try await makeClient().fetchQuota()

        XCTAssertEqual(authorizations, ["Bearer cached-token", "Bearer fresh-token"])
        XCTAssertEqual(tokenRequests, [false, true])
    }

    func testErrorsMapToCases() {
        let quotaBody = Data((#"{"error":{"code":"quota_exceeded","message":"x"},"# + Self.quotaJSON + "}").utf8)
        guard case let .quotaExceeded(quota?) = EchoknotAPIClient.error(status: 429, data: quotaBody) else {
            return XCTFail("Expected quotaExceeded with numbers")
        }
        XCTAssertEqual(quota.enrich.limit, 30)

        let busy = Data(#"{"error":{"type":"busy","code":"busy","message":"AI is busy right now."}}"#.utf8)
        XCTAssertEqual(EchoknotAPIClient.error(status: 503, data: busy), .busy)
        XCTAssertEqual(EchoknotAPIClient.error(status: 429, data: Data()), .busy)
        XCTAssertEqual(EchoknotAPIClient.error(status: 401, data: Data()), .unauthorized)
        XCTAssertEqual(
            EchoknotAPIClient.error(status: 400, data: Data(#"{"error":{"code":"invalid_input","message":"Choose 3 to 8 words."}}"#.utf8)),
            .invalidInput("Choose 3 to 8 words.")
        )
        XCTAssertEqual(EchoknotAPIClient.error(status: 502, data: Data()), .unavailable)
        XCTAssertEqual(
            EchoknotAPIClient.error(status: 403, data: Data(#"{"error":{"code":"premium_required","message":"x"}}"#.utf8)),
            .premiumRequired
        )
    }

    func testOfflineIsReportedAsOffline() async {
        MockURLProtocol.requestHandler = { _ in throw URLError(.notConnectedToInternet) }

        do {
            _ = try await makeClient().fetchQuota()
            XCTFail("Expected offline")
        } catch {
            XCTAssertEqual(error as? AIRequestError, .offline)
        }
    }

    func testErrorsHaveMessagesThatSayWhatToDo() {
        XCTAssertEqual(AIRequestError.busy.errorDescription, "AI is busy right now. Try again in a minute.")
        XCTAssertEqual(AIRequestError.quotaExceeded(nil).errorDescription, "You've used today's AI for this. It resets at midnight.")
        XCTAssertEqual(AIRequestError.consentRequired.errorDescription, "Allow AI in Settings to use this.")
    }
}
