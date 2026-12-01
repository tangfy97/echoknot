import XCTest
@testable import Echoknot

final class FirstSyncMergeTests: XCTestCase {
    private func echo(_ id: String, createdAt: Int64) -> EchoStory {
        EchoStory(
            id: id,
            language: "Dutch",
            sourceStory: "Verhaal \(id)",
            englishStory: "",
            selectedWordIDs: [],
            selectedWords: [],
            createdAt: createdAt
        )
    }

    func testFreshInstallAfterOnboardingHasNoUserContent() {
        // The state that used to overwrite the cloud backup: onboarding done, nothing captured.
        var settings = AppSettings.default
        settings.onboardingSeen = true
        settings.hasAcceptedLegalTerms = true
        settings.targetLanguage = "Swedish"
        let local = TestFixtures.state(vocab: [], settings: settings)

        XCTAssertFalse(local.hasUserContent)
        XCTAssertEqual(local.settings.lastCloudSyncAtMs, 0)
    }

    func testMergeKeepsEveryKnotFromBothSides() {
        let local = TestFixtures.state(vocab: [
            TestFixtures.word(id: "new-on-phone", word: "fiets", createdAt: 300),
            TestFixtures.word(id: "shared", word: "tafel-local", createdAt: 100),
        ])
        let remote = TestFixtures.state(vocab: [
            TestFixtures.word(id: "shared", word: "tafel-remote", createdAt: 100),
            TestFixtures.word(id: "backup-only", word: "gezellig", createdAt: 200),
        ])

        let merged = local.mergedForFirstSync(with: remote)

        XCTAssertEqual(merged.vocab.map(\.id), ["new-on-phone", "backup-only", "shared"])
        XCTAssertEqual(merged.vocab.last?.word, "tafel-local")
    }

    func testMergeCapsEchoListsAtFiveNewest() {
        let local = TestFixtures.state(
            vocab: [TestFixtures.word(word: "a", createdAt: 1)],
            recentEchos: (1...3).map { echo("l\($0)", createdAt: Int64($0)) }
        )
        let remote = TestFixtures.state(
            vocab: [],
            recentEchos: (4...7).map { echo("r\($0)", createdAt: Int64($0)) }
        )

        let merged = local.mergedForFirstSync(with: remote)

        XCTAssertEqual(merged.recentEchos.map(\.id), ["r7", "r6", "r5", "r4", "l3"])
    }

    func testMergeKeepsLocalPreferencesAndTheMostRecentStreak() {
        var localSettings = AppSettings.default
        localSettings.themeMode = .dark
        localSettings.streakCount = 1
        localSettings.lastKnotDateString = "2026-11-20"
        var remoteSettings = AppSettings.default
        remoteSettings.themeMode = .light
        remoteSettings.streakCount = 9
        remoteSettings.lastKnotDateString = "2026-11-30"

        let local = TestFixtures.state(vocab: [TestFixtures.word(word: "a", createdAt: 1)], settings: localSettings)
        let remote = TestFixtures.state(vocab: [], settings: remoteSettings)

        let merged = local.mergedForFirstSync(with: remote)

        XCTAssertEqual(merged.settings.themeMode, .dark)
        XCTAssertEqual(merged.settings.streakCount, 9)
        XCTAssertEqual(merged.settings.lastKnotDateString, "2026-11-30")
    }
}
