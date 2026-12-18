import XCTest
@testable import Echoknot

final class ShareInboxTests: XCTestCase {
    func testInboxKeepsCapturesUntilTaken() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("inbox-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try ShareInbox.append(SharedCapture(word: "fiets"), at: url)
        try ShareInbox.append(SharedCapture(word: "terras", context: "Koffie op het terras."), at: url)
        XCTAssertEqual(ShareInbox.take(at: url).map(\.word), ["fiets", "terras"])
        XCTAssertTrue(ShareInbox.take(at: url).isEmpty)
    }

    func testSharedTextSplitsWordsAndKeepsTheirSentence() {
        let text = SharedText("Ik drink koffie. Het regent op het terras!")
        XCTAssertEqual(text.tokens.map(\.word), ["Ik", "drink", "koffie", "Het", "regent", "op", "het", "terras"])
        XCTAssertEqual(text.tokens.first { $0.word == "terras" }?.sentence, "Het regent op het terras!")
        XCTAssertNil(text.singleWord)
        XCTAssertEqual(SharedText("  gezellig \n").singleWord, "gezellig")
    }

    @MainActor func testImportAddsNewWordsAndGivesExistingOnesTheirSentence() {
        let library = makeLibrary()
        library.updatePreferences { $0.learningLanguage = .dutch }
        let existing = library.addKnot(Knot(word: "Koffie", language: .dutch, translation: "coffee"))
        let added = library.importSharedWords([
            SharedCapture(word: "koffie", context: "Ik drink koffie."),
            SharedCapture(word: " terras ", context: "Op het terras."),
            SharedCapture(word: "  "),
        ])
        XCTAssertEqual(added.map(\.word), ["terras"])
        XCTAssertEqual(added.first?.context, "Op het terras.")
        XCTAssertEqual(added.first?.language, .dutch)
        XCTAssertEqual(library.knot(id: existing.id)?.context, "Ik drink koffie.")
        XCTAssertEqual(library.knots.filter { $0.word.lowercased() == "koffie" }.count, 1)
    }
}
