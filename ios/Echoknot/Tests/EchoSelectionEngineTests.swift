import XCTest
@testable import Echoknot

final class EchoSelectionEngineTests: XCTestCase {
    private let dutch1 = TestFixtures.word(id: "d1", word: "gezellig", context: "Cafe", language: "Dutch", createdAt: 300)
    private let dutch2 = TestFixtures.word(id: "d2", word: "uitwaaien", context: "Beach", language: "Dutch", createdAt: 200)
    private let norwegian = TestFixtures.word(id: "n1", word: "koselig", context: "Home", language: "Norwegian", createdAt: 100)

    func testEntriesByIDAndSelectedWords() {
        let entries = [dutch1, dutch2, norwegian]
        let byID = EchoSelectionEngine.entriesByID(entries)
        let selected = EchoSelectionEngine.selectedWords(from: ["d2", "n1"], orderedEntries: entries)

        XCTAssertEqual(byID["d1"]?.word, "gezellig")
        XCTAssertEqual(selected.map(\.id), ["d2", "n1"])
    }

    func testActiveLanguageAndMixedSelection() {
        XCTAssertEqual(EchoSelectionEngine.activeSelectionLanguage(from: [dutch1, dutch2]), "Dutch")
        XCTAssertNil(EchoSelectionEngine.activeSelectionLanguage(from: [dutch1, norwegian]))
        XCTAssertFalse(EchoSelectionEngine.hasMixedLanguageSelection(from: [dutch1, dutch2]))
        XCTAssertTrue(EchoSelectionEngine.hasMixedLanguageSelection(from: [dutch1, norwegian]))
    }

    func testToggleSelectionGuardsAgainstMixedLanguages() {
        let byID = EchoSelectionEngine.entriesByID([dutch1, norwegian])

        let selectedOne = EchoSelectionEngine.toggleSelection(
            id: "d1",
            selected: [],
            entriesByID: byID,
            activeLanguage: nil,
            hasMixedLanguageSelection: false
        )
        XCTAssertEqual(selectedOne, ["d1"])

        let unchanged = EchoSelectionEngine.toggleSelection(
            id: "n1",
            selected: selectedOne,
            entriesByID: byID,
            activeLanguage: "Dutch",
            hasMixedLanguageSelection: false
        )
        XCTAssertEqual(unchanged, ["d1"])

        let deselected = EchoSelectionEngine.toggleSelection(
            id: "d1",
            selected: selectedOne,
            entriesByID: byID,
            activeLanguage: "Dutch",
            hasMixedLanguageSelection: false
        )
        XCTAssertTrue(deselected.isEmpty)
    }

    func testSingleLanguageSelectionPrefersPreferredLanguage() {
        let selected = EchoSelectionEngine.singleLanguageSelection(
            from: [norwegian, dutch1, dutch2],
            limit: 5,
            preferredLanguage: "Dutch"
        )
        XCTAssertEqual(selected, ["d1", "d2"])

        let fallback = EchoSelectionEngine.singleLanguageSelection(
            from: [norwegian, dutch1, dutch2],
            limit: 1,
            preferredLanguage: "French"
        )
        XCTAssertEqual(fallback, ["n1"])
    }

    func testTopAnchorsOmitsNoAnchor() {
        let noAnchor = TestFixtures.word(id: "x", word: "plain", context: nil, createdAt: 1)
        let anchors = EchoSelectionEngine.topAnchors(from: [dutch1, dutch2, norwegian, noAnchor], limit: 2)

        XCTAssertEqual(anchors.count, 2)
        XCTAssertFalse(anchors.contains("No anchor"))
    }
}
