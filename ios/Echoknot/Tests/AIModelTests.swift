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
        },
        practice: @escaping @Sendable ([String], LearningLanguage, LearnerLocale, ProficiencyLevel) async throws -> (PracticeResult, AIQuotaStatus?) = { words, _, _, _ in
            (PracticeResult(items: words.map { PracticeItem(word: $0, sentence: "Ik zie ___.", answer: $0, hint: "I see it.") }), nil)
        },
        check: @escaping @Sendable (String, String, LearningLanguage, LearnerLocale, ProficiencyLevel) async throws -> (SentenceCheck, AIQuotaStatus?) = { _, sentence, _, _, _ in
            (SentenceCheck(verdict: .correct, corrected: sentence, changes: [], wordUse: "good", wordNote: "", translation: ""), nil)
        }
    ) -> AIModel {
        AIModel(
            gateway: AIGateway(enrich: enrich, generateEcho: echo, practice: practice, check: check, fetchQuota: { AIModelTests.quota() }),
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

    func testFillingNeverMakesATwin() async throws {
        let library = makeLibrary(now: SteppingClock().next)
        library.updatePreferences { $0.aiConsent = .granted }
        let model = makeModel(library: library, enrich: { _, _, _, _, _ in
            (EnrichResult(lemma: "fiets", translation: "bicycle", sampleUsage: "Ik fiets."), nil)
        })
        let first = library.addKnot(Knot(word: "Fiets", language: .dutch))
        try await model.fill(knotID: first.id, detail: .basic, overwrite: false)
        XCTAssertEqual(library.knot(id: first.id)?.word, "fiets")
        let second = library.addKnot(Knot(word: "fietsen", language: .dutch))
        try await model.fill(knotID: second.id, detail: .basic, overwrite: false)
        XCTAssertEqual(library.knot(id: second.id)?.word, "fietsen")
        XCTAssertEqual(library.knot(id: second.id)?.translation, "bicycle")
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

    func testPracticeUsesAtMostThreeOfTheStorysWordsAndKeepsThem() async throws {
        let library = makeLibrary()
        library.updatePreferences { $0.aiConsent = .granted }
        let calls = Calls()
        let model = makeModel(library: library, practice: { words, language, _, _ in
            await calls.record(words)
            XCTAssertEqual(language, .dutch)
            return (PracticeResult(items: words.map { PracticeItem(word: $0, sentence: "Ik zie ___.", answer: $0, hint: "") }), nil)
        })
        let echo = Echo(language: .dutch, story: "…", translation: "", knotIDs: [], words: ["fiets", "regen", "station", "trein", "kaas"])

        let items = try await model.writePractice(for: echo)

        let sent = await calls.words
        XCTAssertEqual(sent.first?.count, 3)
        XCTAssertTrue(Set(sent.first ?? []).isSubset(of: Set(echo.words)))
        XCTAssertEqual(model.practiceByEchoID[echo.id], items)
    }

    func testPracticeAndChecksNeedConsent() async {
        let model = makeModel(
            library: makeLibrary(),
            practice: { _, _, _, _ in XCTFail("must not call the server"); throw AIRequestError.unavailable },
            check: { _, _, _, _, _ in XCTFail("must not call the server"); throw AIRequestError.unavailable }
        )
        let echo = Echo(language: .dutch, story: "…", translation: "", knotIDs: [], words: ["fiets"])
        do {
            try await model.writePractice(for: echo)
            XCTFail("expected consentRequired")
        } catch {
            XCTAssertEqual(error as? AIRequestError, .consentRequired)
        }
        do {
            _ = try await model.check(sentence: "Ik fiets.", for: Knot(word: "fietsen", language: .dutch))
            XCTFail("expected consentRequired")
        } catch {
            XCTAssertEqual(error as? AIRequestError, .consentRequired)
        }
    }

    func testCheckSendsTheKnotsWordAndTheSentence() async throws {
        let library = makeLibrary()
        library.updatePreferences { $0.aiConsent = .granted }
        let model = makeModel(library: library, check: { word, sentence, language, _, _ in
            XCTAssertEqual(word, "gezellig")
            XCTAssertEqual(language, .dutch)
            return (SentenceCheck(verdict: .fixed, corrected: "Het is gezellig.", changes: [.init(from: "Het gezellig", to: "Het is gezellig", why: "verb")], wordUse: "good", wordNote: "", translation: "It's cozy."), nil)
        })

        let result = try await model.check(sentence: "Het gezellig.", for: Knot(word: "gezellig", language: .dutch))

        XCTAssertEqual(result.verdict, .fixed)
        XCTAssertEqual(result.corrected, "Het is gezellig.")
    }
}

final class PracticeGradeTests: XCTestCase {
    func testExactAnswersAreRightIgnoringCaseSpacingAndPunctuation() {
        XCTAssertEqual(PracticeGrade.grade(" Gezellig. ", answer: "gezellig"), .right)
        XCTAssertEqual(PracticeGrade.grade("de  afspraak", answer: "de afspraak"), .right)
    }

    func testAnArticleAccentsOrOneLetterAreClose() {
        XCTAssertEqual(PracticeGrade.grade("afspraak", answer: "de afspraak"), .close)
        XCTAssertEqual(PracticeGrade.grade("die Erfahrung", answer: "Erfahrung"), .close)
        XCTAssertEqual(PracticeGrade.grade("punktlich", answer: "pünktlich"), .close)
        XCTAssertEqual(PracticeGrade.grade("verhuisen", answer: "verhuizen"), .close)
        XCTAssertEqual(PracticeGrade.grade("llave", answer: "la llave"), .close)
    }

    func testOtherWordsAreWrong() {
        XCTAssertEqual(PracticeGrade.grade("", answer: "gezellig"), .wrong)
        XCTAssertEqual(PracticeGrade.grade("leuk", answer: "gezellig"), .wrong)
        XCTAssertEqual(PracticeGrade.grade("de", answer: "het"), .wrong)
        XCTAssertEqual(PracticeGrade.grade("verhuist", answer: "verhuizen"), .wrong)
    }

    func testTheBlankSplitsTheSentence() {
        let item = PracticeItem(word: "fiets", sentence: "Ik neem ___ naar het werk.", answer: "de fiets", hint: "")
        XCTAssertEqual(item.parts.before, "Ik neem ")
        XCTAssertEqual(item.parts.after, " naar het werk.")
        XCTAssertEqual(item.completed, "Ik neem de fiets naar het werk.")
    }
}
