import XCTest
import SwiftUI
import UIKit
@testable import Echoknot

final class ViewSmokeTests: XCTestCase {
    private let sampleEntries: [WordEntry] = [
        TestFixtures.word(
            id: "1",
            word: "koselig",
            translation: "cozy",
            sample: "Det er koselig her.",
            sampleTranslation: "It is cozy here.",
            context: "At home with friends.",
            language: "Norwegian",
            createdAt: 200,
            grammar: WordGrammarInfo(
                partOfSpeech: .adjective,
                comparativeForm: "koseligere",
                superlativeForm: "koseligst"
            )
        ),
        TestFixtures.word(
            id: "2",
            word: "tafel",
            translation: "table",
            sample: "De tafel staat bij het raam.",
            sampleTranslation: "The table is by the window.",
            context: "In a cafe.",
            language: "Dutch",
            createdAt: 100,
            grammar: WordGrammarInfo(
                partOfSpeech: .noun,
                article: "de",
                pluralForm: "tafels",
                diminutiveForm: "tafeltje"
            )
        )
    ]

    @MainActor
    private func render<V: View>(_ view: V, width: CGFloat = 390, height: CGFloat = 844) {
        let host = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: height))
        window.rootViewController = host
        window.makeKeyAndVisible()

        host.loadViewIfNeeded()
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))

        XCTAssertNotNil(host.view)
    }

    @MainActor
    func testDashboardViewRenders() {
        let view = DashboardView(
            vocab: sampleEntries,
            locale: .en,
            streakCount: 3,
            hasStreakToday: true,
            onDelete: { _ in }
        )
        render(view)
    }

    @MainActor
    func testDashboardViewRendersShortQuoteAtLargestFontScale() {
        let view = DashboardView(
            vocab: sampleEntries,
            locale: .en,
            streakCount: 3,
            hasStreakToday: true,
            dailyQuote: DailyQuote(quote: "Hej.", attribution: "Echoknot", translation: "Hi."),
            onDelete: { _ in }
        )
        .dynamicTypeSize(AppFontScale.largest.dynamicTypeSize)

        render(view)
    }

    @MainActor
    func testEchoViewRenders() {
        let view = EchoView(
            vocab: sampleEntries,
            aiQuotaExceeded: false,
            targetLanguage: "Dutch",
            locale: .en,
            onQuotaExceeded: {}
        )
        render(view)
    }

    @MainActor
    func testEchoViewRendersWithStoryAndHighlights() {
        let story = """
        # Story
        - koselig moments in Oslo.

        English:
        Cozy moments in Oslo.
        """
        let view = EchoView(
            vocab: sampleEntries,
            aiQuotaExceeded: true,
            targetLanguage: "Dutch",
            locale: .en,
            onQuotaExceeded: {},
            initialStory: story,
            initialSelected: ["1"]
        )
        render(view)
    }

    @MainActor
    func testKnotDictionaryViewRenders() {
        let view = KnotDictionaryView(
            vocab: sampleEntries,
            locale: .en,
            onDelete: { _ in }
        )
        render(view)
    }

    @MainActor
    func testKnotDictionaryViewRendersLargeLibrary() {
        let entries = (0..<1_200).map { index in
            TestFixtures.word(
                id: "large-\(index)",
                word: "word\(index)",
                translation: "meaning \(index)",
                sample: index.isMultiple(of: 3) ? "Sample sentence \(index)." : nil,
                context: index.isMultiple(of: 4) ? "Captured from context \(index)." : nil,
                language: index.isMultiple(of: 2) ? "Dutch" : "Norwegian",
                createdAt: Int64(index),
                grammar: WordGrammarInfo(partOfSpeech: index.isMultiple(of: 2) ? .noun : .verb)
            )
        }
        let view = KnotDictionaryView(
            vocab: entries,
            locale: .en,
            onDelete: { _ in },
            preferredLanguage: "Dutch"
        )
        render(view)
    }

    @MainActor
    func testAddWordViewRenders() {
        let view = AddWordView(
            aiQuotaExceeded: false,
            autoFillCallsRemaining: 10,
            autoFillDailyLimit: AppSettings.freeDailyAutoFillLimit,
            targetLanguage: "Dutch",
            proficiencyLevel: .beginnerA2,
            locale: .en,
            onAdd: { _ in },
            onQuotaExceeded: {},
            onConsumeAutoFillCredit: {},
            onBack: {}
        )
        render(view)
    }

    @MainActor
    func testAddWordViewRendersAtLargestFontScale() {
        let view = AddWordView(
            aiQuotaExceeded: false,
            autoFillCallsRemaining: 10,
            autoFillDailyLimit: AppSettings.freeDailyAutoFillLimit,
            targetLanguage: "Dutch",
            proficiencyLevel: .beginnerA2,
            locale: .en,
            onAdd: { _ in },
            onQuotaExceeded: {},
            onConsumeAutoFillCredit: {},
            onBack: {}
        )
        .dynamicTypeSize(AppFontScale.largest.dynamicTypeSize)

        render(view)
    }

    @MainActor
    func testSettingsViewRenders() {
        let view = SettingsView(
            settings: .default,
            accountSession: .signedOut,
            cloudSyncState: .localOnly,
            isAccountActionInFlight: false,
            premiumAccessState: .freeTier(nil),
            isPremiumActionInFlight: false,
            locale: .en,
            knotCount: sampleEntries.count,
            favoriteEchoCount: 1,
            dailyAutoFillsUsed: 2,
            dailyAutoFillLimit: AppSettings.freeDailyAutoFillLimit,
            dailyEchosUsed: 1,
            dailyEchoLimit: AppSettings.freeDailyEchoLimit,
            onSaveLanguage: { _ in },
            onToggleRecentPreview: { _ in },
            onReplayWalkthrough: {},
            onSaveAppLanguage: { _ in },
            onSaveThemeMode: { _ in },
            onSaveFontScale: { _ in },
            onSaveProficiencyLevel: { _ in },
            onSaveEchoSentenceLimit: { _ in },
            onSaveRecentKnotsLimit: { _ in },
            onSaveAllKnotsCollapsedLimit: { _ in },
            onExportKnots: { _ in nil },
            onResetAllData: {},
            onSignInWithApple: {},
            onSignOut: {},
            onSyncNow: {},
            onPurchasePremium: {},
            onRestorePremiumPurchases: {},
            onRedeemOfferCode: {},
            onRedeemInviteCode: { _ in false },
            onAcceptLegalTerms: {},
            premiumHasInviteCodePath: false
        )
        render(view)
    }

    @MainActor
    func testRootContainerViewRenders() {
        let controller = AppController(
            stateStore: AppStorage(userDefaults: isolatedUserDefaults(), baseDirectoryURL: FileManager.default.temporaryDirectory),
            initialState: TestFixtures.state(vocab: sampleEntries)
        )
        let view = RootContainerView(controller: controller)
        render(view)
    }

    @MainActor
    func testRootContainerViewRendersAllScreensAndWalkthrough() {
        let controller = AppController(
            stateStore: AppStorage(userDefaults: isolatedUserDefaults(), baseDirectoryURL: FileManager.default.temporaryDirectory),
            initialState: TestFixtures.state(vocab: sampleEntries)
        )

        controller.currentScreen = .add
        render(RootContainerView(controller: controller))

        controller.currentScreen = .echo
        render(RootContainerView(controller: controller))

        controller.currentScreen = .dictionary
        render(RootContainerView(controller: controller))

        controller.currentScreen = .settings
        render(RootContainerView(controller: controller))

        controller.showWalkthrough = true
        render(RootContainerView(controller: controller))
    }

    @MainActor
    func testKnotDetailSheetRenders() {
        let view = KnotDetailSheet(entry: sampleEntries[0], locale: .en, onDelete: { _ in })
        render(view)
    }

    @MainActor
    func testKnotDetailSheetRendersWithAIContextAndFallbacks() {
        var enriched = sampleEntries[0]
        enriched.aiExpansion = WordEntry.AIExpansion(
            exampleSentence: "Det føles koselig i kveld.",
            etymology: "Old Norse",
            synonyms: ["hyggelig", "trivelig"]
        )
        render(KnotDetailSheet(entry: enriched, locale: .en, onDelete: { _ in }))

        let minimal = WordEntry(
            id: "empty",
            word: "plain",
            translation: "plain",
            sampleUsage: nil,
            sampleUsageTranslation: nil,
            context: nil,
            language: "Dutch",
            createdAt: 1,
            tags: [],
            aiExpansion: nil
        )
        render(KnotDetailSheet(entry: minimal, locale: .en, onDelete: { _ in }))
    }

    @MainActor
    func testInfoHintAndPopoverRender() {
        render(InfoHintView(label: "Hint", text: "Helpful text"))
        render(InfoPopoverCard(title: "Title", text: "Body", emphasis: "Important"))
        render(
            Color.clear
                .echoknotInfoPopover(
                    isPresented: .constant(true),
                    title: "Popover",
                    text: "Message",
                    emphasis: "Warning"
                )
        )
    }
}
