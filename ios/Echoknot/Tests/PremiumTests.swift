import XCTest
@testable import Echoknot

final class PremiumTests: XCTestCase {
    func testQuotaDecodesWithAndWithoutFullEntries() throws {
        let old = #"{"tier":"free","enrich":{"used":1,"limit":30,"remaining":29},"echo":{"used":0,"limit":10,"remaining":10}}"#
        XCTAssertNil(try JSONDecoder().decode(AIQuotaStatus.self, from: Data(old.utf8)).full)

        let new = #"{"tier":"free","enrich":{"used":0,"limit":30,"remaining":30},"full":{"used":5,"limit":5,"remaining":0},"echo":{"used":0,"limit":10,"remaining":10}}"#
        XCTAssertEqual(try JSONDecoder().decode(AIQuotaStatus.self, from: Data(new.utf8)).full?.remaining, 0)
    }

    func testEveryFeatureHasAPaywallPage() {
        XCTAssertEqual(Set(PremiumFeature.allCases.map(\.page)), Set(PremiumPage.allCases))
        XCTAssertEqual(PremiumProducts.all.first, PremiumProducts.yearly)
    }

    func testTheSpokenWordIsMarkedOverTheKnots() {
        let text = "Ik neem de fiets."
        let spoken = NSRange(text.range(of: "fiets")!, in: text)
        let marked = Highlight.attributed(text, terms: ["fiets"], spoken: spoken)
        let run = marked.runs.first { String(marked[$0.range].characters) == "fiets" }
        XCTAssertEqual(run?.backgroundColor, .clay)
    }

    func testEveryLearningLanguageHasAVoiceCode() {
        for language in LearningLanguage.allCases {
            XCTAssertTrue(language.speechCode.contains("-"), language.rawValue)
        }
    }
}
