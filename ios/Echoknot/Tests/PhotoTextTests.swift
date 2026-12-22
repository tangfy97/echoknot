import UIKit
import XCTest
@testable import Echoknot

/// Words from a photo: which lines make a sentence, where its words are, and which are saved.
final class PhotoTextTests: XCTestCase {
    /// A line of 20-pixel characters in rows of 40, as wide as its text.
    private func line(_ text: String, row: CGFloat, x: CGFloat = 0, height: CGFloat = 30) -> PhotoText.Line {
        func box(_ from: Int, _ count: Int) -> PhotoText.Box {
            PhotoText.Box(center: CGPoint(x: x + (CGFloat(from) + CGFloat(count) / 2) * 20, y: row * 40 + 20), size: CGSize(width: CGFloat(count) * 20, height: height))
        }
        return PhotoText.Line(text: text, box: box(0, text.count)) { range in
            box(text.distance(from: text.startIndex, to: range.lowerBound), text.distance(from: range.lowerBound, to: range.upperBound))
        }
    }

    private func knot(_ word: String, _ language: LearningLanguage = .dutch, grammar: WordGrammarInfo? = nil) -> Knot {
        Knot(word: word, language: language, grammar: grammar)
    }

    private func savedWords(_ text: PhotoText, _ knots: [Knot]) -> [String] {
        let saved = text.saved(in: knots)
        return text.tokens.filter { saved[$0.id] != nil }.map(\.word)
    }

    func testASentenceRunsOverLines() {
        let text = PhotoText(lines: [line("Morgen neem ik de nieuwe", row: 0), line("fiets mee. Dan gaan we.", row: 1)], language: .dutch)
        let fiets = text.tokens.first { $0.word == "fiets" }
        XCTAssertEqual(fiets?.sentence, "Morgen neem ik de nieuwe fiets mee.")
        XCTAssertEqual(fiets?.boxes, [PhotoText.Box(center: CGPoint(x: 50, y: 60), size: CGSize(width: 100, height: 30))])
        XCTAssertEqual(text.tokens.first?.word, "morgen", "a sentence's capital isn't the word's")
        XCTAssertEqual(text.tokens.last?.sentence, "Dan gaan we.")
    }

    func testAWordSplitAtTheLinesEndIsOneWord() {
        let text = PhotoText(lines: [line("We rijden over het fiets-", row: 0), line("pad naar huis terug nu.", row: 1)], language: .dutch)
        let word = text.tokens.first { $0.word == "fietspad" }
        XCTAssertEqual(word?.boxes.count, 2)
        XCTAssertEqual(word?.sentence, "We rijden over het fietspad naar huis terug nu.")
    }

    func testAMenusLinesStayApart() {
        let text = PhotoText(lines: [line("Kaas", row: 0), line("Gebakken zalm met sla", row: 1), line("KOFFIE 3,50", row: 5), line("4,75", row: 7)], language: .dutch)
        XCTAssertEqual(text.lines.count, 3, "a price alone isn't lit")
        XCTAssertNil(text.tokens.first { $0.word == "kaas" }?.sentence, "a word alone has no sentence")
        XCTAssertEqual(text.tokens.first { $0.word == "zalm" }?.sentence, "Gebakken zalm met sla")
        XCTAssertTrue(text.tokens.contains { $0.word == "koffie" })
        XCTAssertFalse(text.tokens.contains { $0.word.contains("3") }, "prices aren't words")
    }

    func testDishesOfOneLengthStayApart() {
        let lines = [line("Tomatensoep met brood", row: 0), line("Broodje oude kaas erbij", row: 1)]
        let text = PhotoText(lines: lines, language: .dutch)
        XCTAssertEqual(text.tokens.first { $0.word == "kaas" }?.sentence, "Broodje oude kaas erbij")
        XCTAssertTrue(text.tokens.contains { $0.word == "broodje" })
        let german = PhotoText(lines: [line("Morgen kaufe ich ein neues", row: 0), line("Fahrrad für die Stadt.", row: 1)], language: .german)
        XCTAssertEqual(german.tokens.first { $0.word == "Fahrrad" }?.sentence, "Morgen kaufe ich ein neues Fahrrad für die Stadt.")
        let capitals = PhotoText(lines: [line("FIETSEN NIET", row: 0), line("TOEGESTAAN", row: 1)], language: .dutch)
        XCTAssertEqual(capitals.tokens.last?.sentence, "FIETSEN NIET TOEGESTAAN")
    }

    func testWordsAsTheyAreSaved() {
        XCTAssertEqual(PhotoText(lines: [line("Près de l'église", row: 0)], language: .french).tokens.last?.word, "église")
        XCTAssertEqual(PhotoText(lines: [line("BÄCKEREI", row: 0)], language: .german).tokens.map(\.word), ["Bäckerei"])
        XCTAssertEqual(PhotoText(lines: [line("Brot ist da", row: 0)], language: .german).tokens.first?.word, "Brot")
    }

    func testMarksSavedWordsAndTheirForms() {
        let text = PhotoText(lines: [line("De fietsen staan bij het water", row: 0)], language: .dutch)
        XCTAssertEqual(savedWords(text, [knot("fiets"), knot("wat"), knot("staan", .german)]), ["fietsen"], "water isn't a form of wat")
        let irregular = knot("lopen", grammar: WordGrammarInfo(partOfSpeech: .verb, pastForm: "liep, liepen"))
        XCTAssertEqual(savedWords(PhotoText(lines: [line("Zij liepen snel", row: 0)], language: .dutch), [irregular]), ["liepen"])
        XCTAssertEqual(savedWords(PhotoText(lines: [line("어제 자전거를 샀어요", row: 0)], language: .korean), [knot("자전거", .korean)]), ["자전거를"])
    }

    func testMarksPhrasesAndTextWithoutSpaces() {
        let phrase = PhotoText(lines: [line("Ik ga op stap met jou", row: 0)], language: .dutch)
        XCTAssertEqual(savedWords(phrase, [knot("op stap")]), ["op", "stap"])
        let chinese = PhotoText(lines: [line("昨天我买了一辆自行车", row: 0)], language: .chinese)
        XCTAssertEqual(savedWords(chinese, [knot("自行车", .chinese)]).joined(), "自行车")
        XCTAssertEqual(savedWords(chinese, [knot("自", .chinese)]), [], "part of a word isn't the word")
    }

    func testATapFindsTheNearestWord() {
        let text = PhotoText(lines: [line("de fiets", row: 0)], language: .dutch)
        XCTAssertEqual(text.token(at: CGPoint(x: 100, y: 20), reach: 0)?.word, "fiets")
        XCTAssertEqual(text.token(at: CGPoint(x: 100, y: 45), reach: 12)?.word, "fiets")
        XCTAssertNil(text.token(at: CGPoint(x: 100, y: 80), reach: 12))
        let turned = PhotoText.Box(center: .zero, size: CGSize(width: 100, height: 20), angle: .pi / 2)
        XCTAssertEqual(turned.distance(to: CGPoint(x: 0, y: 45)), 0, accuracy: 0.001)
        XCTAssertEqual(turned.distance(to: CGPoint(x: 45, y: 0)), 35, accuracy: 0.001)
    }

    func testPicksTheReadersOwnLanguage() {
        let current = ["en-US", "zh-Hans", "zh-Hant", "nl-NL", "no-NO", "nb-NO", "sv-SE"]
        XCTAssertEqual(PhotoReader.recognitionLanguage(for: .dutch, supported: current), "nl-NL")
        XCTAssertEqual(PhotoReader.recognitionLanguage(for: .norwegian, supported: current), "nb-NO")
        XCTAssertEqual(PhotoReader.recognitionLanguage(for: .chinese, supported: current), "zh-Hans")
        XCTAssertNil(PhotoReader.recognitionLanguage(for: .dutch, supported: ["en-US", "de-DE"]))
    }

    func testPreparesAPhotoUprightAndNoLargerThanItsRead() {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let wide = UIGraphicsImageRenderer(size: CGSize(width: 4000, height: 3000), format: format).image { _ in }
        let photo = PhotoReader.prepared(UIImage(cgImage: wide.cgImage!, scale: 1, orientation: .right))
        XCTAssertEqual(photo.size, CGSize(width: 1950, height: 2600))
        XCTAssertEqual(photo.imageOrientation, .up)
    }
}
