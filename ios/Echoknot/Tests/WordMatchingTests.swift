import XCTest
@testable import Echoknot

/// Finding a word in text, in the library, and for the next story or match round.
@MainActor
final class WordMatchingTests: XCTestCase {
    private func marked(_ text: String, _ terms: [String]) -> [String] {
        Highlight.ranges(in: text, terms: terms).sorted { $0.range.lowerBound < $1.range.lowerBound }.map { String(text[$0.range]) }
    }

    func testMarksInflectionsButNotLongerWords() {
        XCTAssertEqual(marked("Twee fietsen en een fietsje.", ["fiets"]), ["fietsen", "fietsje"])
        XCTAssertEqual(marked("Een regenachtige dag.", ["regen"]), [])
        XCTAssertEqual(marked("Een open deur op zolder.", ["op"]), ["op"])
    }

    func testMarksWordsInTextWithoutSpaces() {
        XCTAssertEqual(marked("私は毎朝窓を開けます。", ["窓"]), ["窓"])
        XCTAssertEqual(marked("他打开窗户看雨。", ["窗户"]), ["窗户"])
        XCTAssertEqual(marked("창문을 열어요.", ["창문"]), ["창문을"])
    }

    func testMarksAKnotsOtherForms() {
        let invite = Knot(word: "uitnodigen", language: .dutch, translation: "to invite", grammar: WordGrammarInfo(partOfSpeech: .verb, presentForm: "nodigt uit", pastForm: "nodigde uit", pastParticiple: "heeft uitgenodigd"))
        XCTAssertEqual(marked("Hij nodigt me uit.", invite.textForms), ["nodigt"])
        XCTAssertEqual(marked("Wij nodigen jullie uit.", invite.textForms), ["nodigen"])
        XCTAssertEqual(marked("Hij heeft mij uitgenodigd.", invite.textForms), ["uitgenodigd"])
        let forget = Knot(word: "vergeten", language: .dutch, grammar: WordGrammarInfo(partOfSpeech: .verb, presentForm: "vergeet", pastForm: "vergat, vergaten"))
        XCTAssertEqual(marked("Hij vergeet het, zij vergaten het.", forget.textForms), ["vergeet", "vergaten"])
        XCTAssertEqual(Knot(word: "fiets", language: .dutch).textForms, ["fiets"])
    }

    func testAStorysFormsLeadToTheirKnots() {
        let library = makeLibrary()
        let forget = library.addKnot(Knot(word: "vergeten", language: .dutch, translation: "to forget", grammar: WordGrammarInfo(partOfSpeech: .verb, presentForm: "vergeet")))
        let echo = Echo(language: .dutch, story: "Hij vergeet alles.", translation: "", knotIDs: [forget.id, "gone"], words: ["vergeten", "weg"])
        XCTAssertEqual(echo.linkedForms(in: library), ["vergeten": forget.id, "vergeet": forget.id])
        XCTAssertTrue(echo.textForms(in: library).contains("weg"))
    }

    func testAccentsMakeAnotherWordAndArticlesDont() {
        let library = makeLibrary()
        let schon = library.addKnot(Knot(word: "schon", language: .german, translation: "already"))
        XCTAssertNil(library.knot(matching: "schön", language: .german))
        XCTAssertEqual(library.knot(matching: " Schon ", language: .german)?.id, schon.id)
        XCTAssertNil(library.knot(matching: "schon", language: .dutch))
        let bike = library.addKnot(Knot(word: "fiets", language: .dutch, translation: "bicycle", grammar: WordGrammarInfo(partOfSpeech: .noun, article: "de")))
        XCTAssertEqual(library.knot(matching: "de fiets", language: .dutch)?.id, bike.id)
        XCTAssertNil(library.knot(matching: "", language: .dutch))
    }

    func testStoriesStartFromWordsNotYetInOne() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let knots = (0..<8).map { Knot(id: "k\($0)", word: "w\($0)", language: .dutch, translation: "m", createdAt: start.addingTimeInterval(Double($0))) }
        XCTAssertEqual(StoryWords.pick(knots: knots, echoes: [], learning: .dutch), ["k7", "k6", "k5", "k4", "k3"])
        let echo = Echo(language: .dutch, story: "", translation: "", knotIDs: ["k7", "k6", "k5"], words: [])
        XCTAssertEqual(StoryWords.pick(knots: knots, echoes: [echo], learning: .dutch), ["k4", "k3", "k2", "k1", "k0"])
        // Learning something with no words yet: the language that has them.
        XCTAssertEqual(StoryWords.language(knots: knots, learning: .french), .dutch)
        XCTAssertNil(StoryWords.language(knots: Array(knots.prefix(2)), learning: .dutch))
    }

    func testShuffleBringsOtherWords() {
        let knots = (0..<12).map { Knot(id: "k\($0)", word: "w\($0)", language: .dutch, translation: "m") }
        let first = StoryWords.pick(knots: knots, echoes: [], learning: .dutch)
        let next = StoryWords.shuffle(first, knots: knots, echoes: [], in: .dutch)
        XCTAssertEqual(next.count, 5)
        XCTAssertTrue(Set(first).isDisjoint(with: next))
        // With too few others, some stay.
        XCTAssertEqual(StoryWords.shuffle(first, knots: Array(knots.suffix(7)), echoes: [], in: .dutch).count, 5)
    }

    func testMatchRound() throws {
        let knots = (0..<9).map { Knot(id: "k\($0)", word: "w\($0)", language: .dutch, translation: "m\($0)") }
        for _ in 0..<30 {
            var game = try XCTUnwrap(TieGame.round(knots: knots, learning: .dutch))
            XCTAssertEqual(game.pairs.count, 5)
            XCTAssertEqual(Set(game.pairs.map(\.id)), Set(game.meanings.map(\.id)))
            XCTAssertNotEqual(game.pairs, game.meanings)
            XCTAssertFalse(game.tie(word: game.pairs[0].id, meaning: game.pairs[1].id))
            for pair in game.pairs { XCTAssertTrue(game.tie(word: pair.id, meaning: pair.id)) }
            XCTAssertTrue(game.isFinished)
            let next = try XCTUnwrap(TieGame.round(knots: knots, learning: .dutch, last: Set(game.pairs.map(\.id))))
            XCTAssertEqual(Set(next.pairs.map(\.id)).subtracting(game.pairs.map(\.id)).count, 4)
        }
    }

    func testMatchRoundNeverHasTwoRightAnswers() {
        let knots = ["knus", "gezellig", "leuk"].map { Knot(word: $0, language: .dutch, translation: "Cosy") } + [Knot(word: "zon", language: .dutch, translation: "sun")]
        XCTAssertNil(TieGame.round(knots: knots, learning: .dutch))
    }

    func testSharedWordWithAnotherAccentIsKept() {
        let library = makeLibrary()
        library.updatePreferences { $0.learningLanguage = .german }
        library.addKnot(Knot(word: "schon", language: .german, translation: "already"))
        XCTAssertEqual(library.importSharedWords([SharedCapture(word: "schön")]).map(\.word), ["schön"])
    }

    func testWordCardDraws() throws {
        let knot = Knot(word: "fiets", language: .dutch, translation: "bicycle", example: "Ik ga met de fiets.", exampleTranslation: "I go by bike.")
        let image = try XCTUnwrap(WordCard(knot: knot).png().flatMap(UIImage.init))
        let picture = XCTAttachment(image: image)
        picture.name = "word-card"
        picture.lifetime = .keepAlways
        add(picture)
        XCTAssertEqual(image.size.width * image.scale, 1080)
        XCTAssertEqual(image.size.height * image.scale, 1350)
    }
}
