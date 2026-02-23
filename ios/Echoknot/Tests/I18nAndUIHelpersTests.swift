import XCTest
import SwiftUI
import Foundation
@testable import Echoknot

final class I18nAndUIHelpersTests: XCTestCase {
    func testResolveLocaleHonorsExplicitPreference() {
        XCTAssertEqual(I18n.resolveLocale(.en), .en)
        XCTAssertEqual(I18n.resolveLocale(.zhCN), .zhCN)
        XCTAssertEqual(I18n.resolveLocale(.zhTW), .zhTW)
    }

    func testTranslationInterpolationAndFallback() {
        let subtitle = I18n.t(.en, "header_home_subtitle", ["count": 12])
        XCTAssertTrue(subtitle.contains("12"))

        let fallback = I18n.t(.en, "missing_key")
        XCTAssertEqual(fallback, "missing_key")
    }

    func testLearningLanguageLabelsAcrossLocales() {
        XCTAssertEqual(UIHelpers.learningLanguageLabel("Dutch", locale: .en), "Dutch")
        XCTAssertEqual(UIHelpers.learningLanguageLabel("Dutch", locale: .zhCN), "荷兰语")
        XCTAssertEqual(UIHelpers.learningLanguageLabel("Dutch", locale: .zhTW), "荷蘭語")
        XCTAssertEqual(UIHelpers.learningLanguageLabel("Swedish", locale: .en), "Swedish")
        XCTAssertEqual(UIHelpers.learningLanguageLabel("Swedish", locale: .zhCN), "瑞典语")
        XCTAssertEqual(UIHelpers.learningLanguageLabel("Swedish", locale: .zhTW), "瑞典語")
    }

    func testGetAnchorFromContext() {
        let entry = TestFixtures.word(
            word: "bonjour",
            context: "At the station, waiting for train.",
            createdAt: 100
        )
        XCTAssertEqual(UIHelpers.getAnchor(entry), "At the station")

        let emptyContextEntry = TestFixtures.word(word: "hei", context: "   ", createdAt: 100)
        XCTAssertEqual(UIHelpers.getAnchor(emptyContextEntry), "No anchor")
    }

    func testSplitEchoStoryParsesEnglishSection() {
        let raw = "Hei der!\n\nEnglish:\nHello there!"
        let parsed = UIHelpers.splitEchoStory(raw)

        XCTAssertEqual(parsed.source, "Hei der!")
        XCTAssertEqual(parsed.english, "Hello there!")
    }

    func testSplitEchoStoryParsesTranslationSection() {
        let raw = "Hei der!\n\nTranslation:\n你好！"
        let parsed = UIHelpers.splitEchoStory(raw)

        XCTAssertEqual(parsed.source, "Hei der!")
        XCTAssertEqual(parsed.english, "你好！")
    }

    func testLearningLanguageOptionsIncludeEnglishForChineseLocales() {
        let englishOptions = UIHelpers.learningLanguageOptions(for: .en)
        let zhCNOptions = UIHelpers.learningLanguageOptions(for: .zhCN)
        let zhTWOptions = UIHelpers.learningLanguageOptions(for: .zhTW)

        XCTAssertFalse(englishOptions.contains("English"))
        XCTAssertTrue(englishOptions.contains("Swedish"))

        XCTAssertEqual(zhCNOptions.first, "English")
        XCTAssertEqual(zhTWOptions.first, "English")
        XCTAssertFalse(zhCNOptions.contains("Chinese"))
        XCTAssertFalse(zhTWOptions.contains("Chinese"))
    }

    func testLearningLanguageOptionsDoNotReinsertDisallowedCurrentLanguage() {
        let englishOptions = UIHelpers.learningLanguageOptions(for: .en, include: "English")
        XCTAssertFalse(englishOptions.contains("English"))

        let zhOptions = UIHelpers.learningLanguageOptions(for: .zhCN, include: "Chinese")
        XCTAssertFalse(zhOptions.contains("Chinese"))
    }

    func testMatchesFirstLetterQueryMatchesTokenPrefix() {
        XCTAssertTrue(
            UIHelpers.matchesFirstLetterQuery(
                "v",
                fields: ["vän", "hello there"]
            )
        )
        XCTAssertTrue(
            UIHelpers.matchesFirstLetterQuery(
                "tr",
                fields: ["no match", "train station"]
            )
        )
    }

    func testMatchesFirstLetterQueryRejectsMiddleSubstringOnly() {
        XCTAssertFalse(
            UIHelpers.matchesFirstLetterQuery(
                "ain",
                fields: ["train station", "hello world"]
            )
        )
    }

    func testChineseLearningLabelClearlyStatesSimplifiedMainland() {
        XCTAssertEqual(UIHelpers.learningLanguageLabel("Chinese", locale: .en), "Chinese (Simplified, Mainland China)")
        XCTAssertEqual(UIHelpers.learningLanguageLabel("Chinese", locale: .zhCN), "中文（简体，中国大陆）")
        XCTAssertEqual(UIHelpers.learningLanguageLabel("Chinese", locale: .zhTW), "中文（簡體，中國大陸）")
    }

    func testNormalizedMarkdownLineRemovesFormatting() {
        let line = "## **Title** with `code`"
        let normalized = UIHelpers.normalizedMarkdownLine(line)

        XCTAssertEqual(normalized, "Title with code")
    }

    func testHighlightedSampleSentenceKeepsOriginalText() {
        let sentence = "Ik vind koselig momenten heel fijn."
        let highlighted = UIHelpers.highlightedSampleSentence(sentence, knot: "koselig")

        XCTAssertEqual(String(highlighted.characters), sentence)
    }

    func testHighlightedSampleSentenceCoversInflectedWordSuffix() {
        let sentence = "Det var hyggelige minner i går."
        let highlighted = UIHelpers.highlightedSampleSentence(sentence, knot: "hyggelig")
        guard let tokenRange = highlighted.range(of: "hyggelige") else {
            return XCTFail("Expected inflected token to exist")
        }

        let tokenSlice = highlighted[tokenRange]
        let hasRuns = tokenSlice.runs.count > 0
        let allRunsHighlighted = tokenSlice.runs.allSatisfy { $0.backgroundColor != nil }

        XCTAssertTrue(hasRuns)
        XCTAssertTrue(allRunsHighlighted)
    }

    func testContainsInflectedMatchDetectsWordVariants() {
        XCTAssertTrue(UIHelpers.containsInflectedMatch(in: "Det var hyggelige minner i går.", term: "hyggelig"))
        XCTAssertFalse(UIHelpers.containsInflectedMatch(in: "Det var fint i går.", term: "hyggelig"))
    }

    func testNormalizedHighlightTermsTrimsDeduplicatesAndSortsByLength() {
        let normalized = UIHelpers.normalizedHighlightTerms([" knot ", "knots", "knot", "", "knots  "])
        XCTAssertEqual(normalized, ["knots", "knot"])
    }

    func testHighlightedTerminologyKeepsOriginalText() {
        let text = "Open Echo chamber to review your knot."
        let highlighted = UIHelpers.highlightedTerminology(text, locale: .en)

        XCTAssertEqual(String(highlighted.characters), text)
    }

    func testRenderBrandAwareTextContainsBrandWord() {
        let rendered = UIHelpers.renderBrandAwareText("hello Echoknot world")
        let mirror = Mirror(reflecting: rendered)

        XCTAssertFalse(mirror.children.isEmpty)
    }

    func testNewExportAndEchoKeysAreLocalizedForChineseLocales() {
        for locale in [AppLocale.zhCN, .zhTW] {
            let exportPDF = I18n.t(locale, "settings_export_pdf_button")
            let echoToggle = I18n.t(locale, "echo_toggle_list")
            XCTAssertNotEqual(exportPDF, "settings_export_pdf_button")
            XCTAssertNotEqual(echoToggle, "echo_toggle_list")
        }
    }
}
