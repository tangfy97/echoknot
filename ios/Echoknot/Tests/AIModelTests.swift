import XCTest
@testable import Echoknot

@MainActor
final class AIModelTests: XCTestCase {
    private actor Calls {
        private(set) var words: [[String]] = []
        func record(_ words: [String]) { self.words.append(words) }
    }

    nonisolated private static func quota(fills: Int = 0, stories: Int = 0) -> AIQuotaStatus {
        AIQuotaStatus(
            tier: "free",
            enrich: .init(used: fills, limit: 30, remaining: 30 - fills),
            echo: .init(used: stories, limit: 10, remaining: 10 - stories)
        )
    }

    private func makeModel(
        library: LibraryStore,
        enrich: @escaping @Sendable (String, LearningLanguage, LearnerLocale, ProficiencyLevel, AIDetail) async throws -> (EnrichResult, AIQuotaStatus?) = { _, _, _, _, _ in
            (EnrichResult(translation: "bicycle", sampleUsage: "Ik fiets."), AIModelTests.quota(fills: 1))
        },
        echo: @escaping @Sendable ([String], LearningLanguage, LearnerLocale, ProficiencyLevel, Int) async throws -> (EchoResult, AIQuotaStatus?) = { _, _, _, _, _ in
            (EchoResult(story: "Het regent.", translation: "It rains."), AIModelTests.quota(stories: 1))
        }
    ) -> AIModel {
        AIModel(
            gateway: AIGateway(enrich: enrich, generateEcho: echo, fetchQuota: { AIModelTests.quota() }),
            library: library,
            learner: { .english }
        )
    }

    func testNothingIsSentWithoutConsent() async {
        let library = makeLibrary()
        let model = makeModel(library: library, enrich: { _, _, _, _, _ in
            XCTFail("must not call the server")
            throw AIRequestError.unavailable
        })

        do {
            _ = try await model.lookUp(word: "fiets", language: .dutch)
            XCTFail("expected consentRequired")
        } catch {
            XCTAssertEqual(error as? AIRequestError, .consentRequired)
        }

        let knot = library.addKnot(Knot(word: "fiets", language: .dutch))
        model.fillAfterCapture(knotID: knot.id)
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertTrue(library.knot(id: knot.id)?.needsMeaning == true)
    }

    func testFillAfterCaptureFillsAnEmptyKnot() async {
        let library = makeLibrary(now: SteppingClock().next)
        library.updatePreferences { $0.aiConsent = .granted }
        let model = makeModel(library: library)
        let knot = library.addKnot(Knot(word: "fiets", language: .dutch, context: "Station"))

        model.fillAfterCapture(knotID: knot.id)
        for _ in 0..<50 where library.knot(id: knot.id)?.needsMeaning == true {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }

        XCTAssertEqual(library.knot(id: knot.id)?.translation, "bicycle")
        XCTAssertEqual(library.knot(id: knot.id)?.context, "Station")
        XCTAssertEqual(model.fillsLeft, 29)
    }

    func testQuotaErrorKeepsTheServersNumbers() async {
        let library = makeLibrary()
        library.updatePreferences { $0.aiConsent = .granted }
        let model = makeModel(library: library, enrich: { _, _, _, _, _ in
            throw AIRequestError.quotaExceeded(AIModelTests.quota(fills: 30))
        })

        _ = try? await model.lookUp(word: "fiets", language: .dutch)

        XCTAssertEqual(model.fillsLeft, 0)
    }

    func testStoryUsesAtMostEightWordsAndIsSaved() async throws {
        let library = makeLibrary(now: SteppingClock().next)
        library.updatePreferences {
            $0.aiConsent = .granted
            $0.echoSentences = 7
        }
        let calls = Calls()
        let model = makeModel(library: library, echo: { words, _, _, _, sentences in
            await calls.record(words)
            XCTAssertEqual(sentences, 7)
            return (EchoResult(story: "Het regent.", translation: "It rains."), nil)
        })
        let knots = (1...10).map { Knot(id: "k\($0)", word: "woord\($0)", language: .dutch) }

        let echo = try await model.writeStory(from: knots)

        let sent = await calls.words
        XCTAssertEqual(sent.first?.count, 8)
        XCTAssertEqual(echo.knotIDs.count, 8)
        XCTAssertEqual(library.echoes.first?.story, "Het regent.")
    }
}
