import XCTest
@testable import Echoknot

final class AddWordDraftEngineTests: XCTestCase {
    func testCanCaptureRules() {
        XCTAssertFalse(AddWordDraftEngine.canCapture(word: "", translation: "", isAutoFilling: false))
        XCTAssertFalse(AddWordDraftEngine.canCapture(word: "koselig", translation: "", isAutoFilling: false))
        XCTAssertTrue(AddWordDraftEngine.canCapture(word: "koselig", translation: "", isAutoFilling: true))
        XCTAssertTrue(AddWordDraftEngine.canCapture(word: "koselig", translation: "cozy", isAutoFilling: false))
    }

    func testBuildDraftReturnsNilWhenRequiredFieldsMissing() {
        let draft = AddWordDraftEngine.buildDraft(
            word: "",
            translation: "",
            isAutoFilling: false,
            sampleUsage: "",
            sampleUsageTranslation: "",
            context: "",
            language: "Norwegian"
        )
        XCTAssertNil(draft)
    }

    func testBuildDraftUsesFallbackTranslationWhenEmpty() {
        let draft = AddWordDraftEngine.buildDraft(
            word: "koselig",
            translation: "",
            isAutoFilling: true,
            sampleUsage: "Det er koselig her.",
            sampleUsageTranslation: "It is cozy here.",
            context: "home",
            language: "Norwegian"
        )

        XCTAssertEqual(draft?.word, "koselig")
        XCTAssertEqual(draft?.translation, "...")
        XCTAssertEqual(draft?.language, "Norwegian")
    }

    func testApplyHintBehavior() {
        XCTAssertEqual(AddWordDraftEngine.applyHint("Cafe", to: "  "), "Cafe")
        XCTAssertEqual(AddWordDraftEngine.applyHint("Cafe", to: "At home"), "At home · Cafe")
        XCTAssertEqual(AddWordDraftEngine.applyHint("Cafe", to: "At home · Cafe"), "At home · Cafe")
    }
}
