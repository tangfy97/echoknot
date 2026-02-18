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
