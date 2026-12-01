import XCTest
@testable import Echoknot

final class SayingTests: XCTestCase {
    func testEveryLanguageHasAFullSetOfSayings() {
        for language in LearningLanguage.allCases {
            let sayings = Saying.all(for: language)
            XCTAssertGreaterThanOrEqual(sayings.count, 12, "\(language)")
            XCTAssertEqual(Set(sayings.map(\.text)).count, sayings.count, "duplicate saying in \(language)")
            for saying in sayings {
                XCTAssertFalse(saying.text.isEmpty)
                XCTAssertFalse(saying.english.isEmpty)
                XCTAssertFalse(saying.simplified.isEmpty)
                XCTAssertFalse(saying.traditional.isEmpty)
            }
        }
    }

    func testTheSayingHoldsAllDayAndChangesTomorrow() {
        let calendar = Calendar(identifier: .gregorian)
        let morning = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 7))!
        let evening = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 23))!
        let tomorrow = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 7))!
        let today = Saying.ofTheDay(for: .dutch, on: morning, calendar: calendar)
        XCTAssertEqual(today, Saying.ofTheDay(for: .dutch, on: evening, calendar: calendar))
        XCTAssertNotEqual(today, Saying.ofTheDay(for: .dutch, on: tomorrow, calendar: calendar))
    }
}
