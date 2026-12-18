import XCTest
import CoreSpotlight
@testable import Echoknot

final class WidgetSnapshotTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        return calendar
    }

    func testSnapshotKeepsWordsWithAMeaningOldestFirst() {
        let old = Date(timeIntervalSince1970: 1_700_000_000)
        let knots = [
            Knot(word: "huis", language: .dutch, translation: "house", createdAt: old.addingTimeInterval(60)),
            Knot(word: "fiets", language: .dutch, translation: "bicycle", createdAt: old),
            Knot(word: "gezellig", language: .dutch),
            Knot(word: "kat", language: .dutch, translation: "cat", deletedAt: .now),
        ]
        let snapshot = WidgetSnapshot(knots: knots, language: .dutch, locale: .english)
        XCTAssertEqual(snapshot.words.map(\.word), ["fiets", "huis"])
        XCTAssertEqual(snapshot.sayings.count, Saying.all(for: .dutch).count)
        XCTAssertEqual(snapshot.sayings.first?.meaning, Saying.all(for: .dutch).first?.english)
    }

    func testWidgetPicksTheSameWordAndSayingAsToday() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let knots = (0..<7).map { Knot(word: "w\($0)", language: .dutch, translation: "m\($0)", createdAt: start.addingTimeInterval(Double($0) * 3600)) }
        let snapshot = WidgetSnapshot(knots: knots, language: .dutch, locale: .english)
        for offset in 0..<10 {
            let day = start.addingTimeInterval(Double(offset) * 86_400 + 43_200)
            let today = DailyPick.ofTheDay(knots, createdAt: \.createdAt, on: day, calendar: calendar)
            XCTAssertEqual(snapshot.word(on: day, calendar: calendar)?.id, today?.id)
            XCTAssertEqual(snapshot.saying(on: day, calendar: calendar)?.text, Saying.ofTheDay(for: .dutch, on: day, calendar: calendar).text)
        }
    }

    func testSavesOnlyWhenChanged() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("widget-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let snapshot = WidgetSnapshot(knots: [Knot(word: "fiets", language: .dutch, translation: "bicycle")], language: .dutch, locale: .english)
        XCTAssertTrue(try snapshot.save(to: url))
        XCTAssertFalse(try snapshot.save(to: url))
        XCTAssertEqual(WidgetSnapshot.load(from: url), snapshot)
    }
}

final class SpotlightIndexTests: XCTestCase {
    func testEachWordBecomesASearchableItemThatOpensItsKnot() {
        let word = WidgetSnapshot.Word(id: "k1", word: "de fiets", meaning: "bicycle", createdAt: .now, term: "fiets", example: "Ik fiets.", exampleMeaning: nil)
        let item = SpotlightIndex.items(for: [word])[0]
        XCTAssertEqual(item.uniqueIdentifier, "k1")
        XCTAssertEqual(item.domainIdentifier, SpotlightIndex.domain)
        XCTAssertEqual(item.attributeSet.title, "de fiets")
        XCTAssertEqual(item.attributeSet.contentDescription, "bicycle\nIk fiets.")
        XCTAssertEqual(item.attributeSet.keywords, ["fiets", "bicycle"])
    }
}
