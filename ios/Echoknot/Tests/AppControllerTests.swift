import XCTest
@testable import Echoknot

final class AppControllerTests: XCTestCase {
    actor MockStateStore: AppStateStore {
        struct SaveRecord: Sendable {
            let state: PersistedState
            let sequence: UInt64
        }

        var loadStateResult: PersistedState
        var loadDelayNs: UInt64
        private(set) var saves: [SaveRecord] = []

        init(loadStateResult: PersistedState, loadDelayNs: UInt64 = 0) {
            self.loadStateResult = loadStateResult
            self.loadDelayNs = loadDelayNs
        }

        func loadAppState() async -> PersistedState {
            if loadDelayNs > 0 {
                try? await Task.sleep(nanoseconds: loadDelayNs)
            }
            return loadStateResult
        }

        func saveAppState(_ state: PersistedState, sequence: UInt64) async {
            saves.append(SaveRecord(state: state, sequence: sequence))
        }

        func recordedSaves() -> [SaveRecord] {
            saves
        }
    }

    @MainActor
    final class MockPremiumService: PremiumEntitlementServing {
        var currentState: PremiumAccessState
        var hasInviteCodePath: Bool = false
        private var observer: (@MainActor (PremiumAccessState) -> Void)?

        init(currentState: PremiumAccessState) {
            self.currentState = currentState
        }

        func startObserving(_ onChange: @escaping @MainActor (PremiumAccessState) -> Void) {
            observer = onChange
            observer?(currentState)
        }

        func purchasePremium() async throws -> PremiumAccessState {
            currentState = .premium(nil)
            observer?(currentState)
            return currentState
        }

        func restorePurchases() async throws -> PremiumAccessState {
            observer?(currentState)
            return currentState
        }

        func presentOfferCodeRedemptionSheet() {}

        @discardableResult
        func redeemInviteCode(_ code: String) -> Bool { false }
    }

    private func waitUntil(
        timeout: TimeInterval = 1,
        pollEveryNs: UInt64 = 20_000_000,
        condition: @escaping () async -> Bool
    ) async {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if await condition() { return }
            try? await Task.sleep(nanoseconds: pollEveryNs)
        }
        XCTFail("Condition was not met within \(timeout)s")
    }

    private func makeAIClient(
        expandWord: @escaping @Sendable (_ word: String, _ language: String) async throws -> WordEntry.AIExpansion = { _, _ in
            WordEntry.AIExpansion(exampleSentence: "Example", etymology: "Root", synonyms: ["alt"])
        },
        autoFillWord: @escaping @Sendable (_ word: String, _ language: String, _ locale: AppLocale, _ proficiencyLevel: AppProficiencyLevel) async throws -> AutoFillResult = { _, _, _, _ in
            AutoFillResult(
                translation: "cozy",
                sampleUsage: "Example usage",
                sampleUsageTranslation: "Example usage translation",
                etymology: "Unknown",
                synonyms: ["alt"],
                grammar: nil
            )
        },
        refreshWordDetails: @escaping @Sendable (_ word: String, _ language: String, _ locale: AppLocale, _ proficiencyLevel: AppProficiencyLevel) async throws -> WordRefreshResult = { _, _, _, _ in
            WordRefreshResult(
                translation: "cozy",
                sampleUsage: "Example usage",
                sampleUsageTranslation: "Example usage translation",
                etymology: "Unknown",
                synonyms: ["alt"],
                grammar: nil,
                exampleSentence: "Example sentence",
                exampleClauses: ["Example clause"]
            )
        },
        isQuotaExceededError: @escaping @Sendable (_ error: Error) -> Bool = { error in
            (error as? AIServiceError)?.code == .quotaExceeded
        }
    ) -> AIClient {
        AIClient(
            expandWord: expandWord,
            autoFillWord: autoFillWord,
            refreshWordDetails: refreshWordDetails,
            isQuotaExceededError: isQuotaExceededError
        )
    }

    @MainActor
    func testStartLoadsStateAndSortsByCreatedAtDescending() async {
        let old = TestFixtures.word(word: "old", createdAt: 100)
        let new = TestFixtures.word(word: "new", createdAt: 200)
        let loadedState = TestFixtures.state(vocab: [old, new])
        let store = MockStateStore(loadStateResult: loadedState)

        let controller = AppController(stateStore: store)
        controller.start()

        await waitUntil {
            await store.recordedSaves().isEmpty && controller.vocab.count == 2
        }

        XCTAssertEqual(controller.vocab.map(\.word), ["new", "old"])
    }

    @MainActor
    func testUpdateSettingsPersistsSnapshotWhenInitialized() async {
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(stateStore: store, initialState: .default)

        controller.updateSettings { $0.targetLanguage = "French" }

        await waitUntil {
            await store.recordedSaves().count == 1
        }

        let save = await store.recordedSaves().first
        XCTAssertEqual(save?.state.settings.targetLanguage, "French")
        XCTAssertEqual(save?.sequence, 1)
    }

    @MainActor
    func testRefreshDailyAIQuotaIfNeededResetsStaleCounters() async {
        let store = MockStateStore(loadStateResult: .default)
        var settings = AppSettings.default
        settings.dailyAutoFillCount = 7
        settings.dailyEchoCount = 3
        settings.dailyAICallDate = "2000-01-01"
        let controller = AppController(
            stateStore: store,
            aiClient: makeAIClient(),
            initialState: TestFixtures.state(vocab: [], settings: settings)
        )

        controller.refreshDailyAIQuotaIfNeeded()

        await waitUntil {
            await store.recordedSaves().count == 1
        }

        XCTAssertEqual(controller.settings.dailyAutoFillCount, 0)
        XCTAssertEqual(controller.settings.dailyEchoCount, 0)
        XCTAssertNotEqual(controller.settings.dailyAICallDate, "2000-01-01")
        XCTAssertFalse(controller.settings.dailyAICallDate.isEmpty)
    }

    @MainActor
    func testDailyAILimitsFollowPremiumEntitlement() {
        let store = MockStateStore(loadStateResult: .default)
        var settings = AppSettings.default
        settings.dailyAutoFillCount = 29
        settings.dailyEchoCount = 9
        let initialState = TestFixtures.state(vocab: [], settings: settings)

        let freeController = AppController(
            stateStore: store,
            aiClient: makeAIClient(),
            premiumService: MockPremiumService(currentState: .freeTier(nil)),
            initialState: initialState
        )
        XCTAssertEqual(freeController.dailyAutoFillLimit, AppSettings.freeDailyAutoFillLimit)
        XCTAssertEqual(freeController.dailyEchoLimit, AppSettings.freeDailyEchoLimit)
        XCTAssertEqual(freeController.remainingDailyAutoFills, 1)
        XCTAssertEqual(freeController.remainingDailyEchos, 1)

        let premiumController = AppController(
            stateStore: store,
            aiClient: makeAIClient(),
            premiumService: MockPremiumService(currentState: .premium(nil)),
            initialState: initialState
        )
        XCTAssertEqual(premiumController.dailyAutoFillLimit, AppSettings.premiumDailyAutoFillLimit)
        XCTAssertEqual(premiumController.dailyEchoLimit, AppSettings.premiumDailyEchoLimit)
        XCTAssertEqual(premiumController.remainingDailyAutoFills, 171)
        XCTAssertEqual(premiumController.remainingDailyEchos, 21)
    }

    @MainActor
    func testWarmStateIsVisibleBeforeHydration() {
        let warm = TestFixtures.state(vocab: [TestFixtures.word(word: "warm", createdAt: 100)])
        let store = MockStateStore(loadStateResult: .default, loadDelayNs: 300_000_000)

        let controller = AppController(stateStore: store, initialState: warm)

        XCTAssertEqual(controller.vocab.map(\.word), ["warm"])
    }

    @MainActor
    func testMutationBeforeHydrationIsNotOverwrittenByDelayedLoad() async {
        let warm = TestFixtures.state(vocab: [TestFixtures.word(word: "warm", createdAt: 100)])
        let loaded = TestFixtures.state(vocab: [TestFixtures.word(word: "loaded", createdAt: 200)])
        let store = MockStateStore(loadStateResult: loaded, loadDelayNs: 300_000_000)
        let controller = AppController(stateStore: store, initialState: warm)

        controller.start()
        controller.updateSettings { $0.showRecentPreview = false }

        try? await Task.sleep(nanoseconds: 500_000_000)

        XCTAssertEqual(controller.vocab.map(\.word), ["warm"])
        XCTAssertEqual(controller.settings.showRecentPreview, false)
    }

    @MainActor
    func testLoadStateUpdatesWalkthroughVisibilityToMatchOnboardingFlag() async {
        var warmSettings = AppSettings.default
        warmSettings.onboardingSeen = false
        let warmState = TestFixtures.state(vocab: [], settings: warmSettings)

        var loadedSettings = AppSettings.default
        loadedSettings.onboardingSeen = true
        let loadedState = TestFixtures.state(vocab: [TestFixtures.word(word: "loaded", createdAt: 100)], settings: loadedSettings)

        let store = MockStateStore(loadStateResult: loadedState)
        let controller = AppController(stateStore: store, initialState: warmState)

        XCTAssertTrue(controller.showWalkthrough)

        controller.start()
        await waitUntil {
            controller.vocab.first?.word == "loaded"
        }

        XCTAssertFalse(controller.showWalkthrough)
    }

    @MainActor
    func testStartRefreshesDailyQuotaAfterHydration() async {
        var loadedSettings = AppSettings.default
        loadedSettings.dailyAutoFillCount = 4
        loadedSettings.dailyEchoCount = 2
        loadedSettings.dailyAICallDate = "2000-01-01"
        let loadedState = TestFixtures.state(vocab: [], settings: loadedSettings)
        let store = MockStateStore(loadStateResult: loadedState)
        let controller = AppController(stateStore: store, aiClient: makeAIClient())

        controller.start()

        await waitUntil {
            controller.settings.dailyAutoFillCount == 0 &&
            controller.settings.dailyEchoCount == 0 &&
            controller.settings.dailyAICallDate != "2000-01-01"
        }

        XCTAssertFalse(controller.settings.dailyAICallDate.isEmpty)
    }

    @MainActor
    func testDeleteWordRemovesAndPersists() async {
        let entry = TestFixtures.word(id: "1", word: "delete-me", createdAt: 100)
        let initial = TestFixtures.state(vocab: [entry])
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(stateStore: store, initialState: initial)

        controller.deleteWord("1")

        await waitUntil {
            await store.recordedSaves().count == 1
        }

        XCTAssertTrue(controller.vocab.isEmpty)
        let save = await store.recordedSaves().first
        XCTAssertEqual(save?.state.vocab.count, 0)
    }

    @MainActor
    func testAddWordAddsEntryThenPersistsAIExpansion() async {
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(
            stateStore: store,
            aiClient: makeAIClient(),
            initialState: .default
        )

        let draft = WordDraft(
            word: "koselig",
            translation: "cozy",
            sampleUsage: "Det er koselig her.",
            sampleUsageTranslation: "It is cozy here.",
            context: "Home",
            language: "Norwegian",
            tags: []
        )
        controller.addWord(draft)

        await waitUntil(timeout: 2) {
            await store.recordedSaves().count >= 2
        }

        XCTAssertEqual(controller.vocab.first?.word, "koselig")
        XCTAssertEqual(controller.vocab.first?.aiExpansion?.synonyms, ["alt"])
    }

    @MainActor
    func testAddWordQuotaErrorMarksQuotaExceeded() async {
        struct QuotaFailure: Error {}
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(
            stateStore: store,
            aiClient: makeAIClient(
                expandWord: { _, _ in throw QuotaFailure() },
                isQuotaExceededError: { _ in true }
            ),
            initialState: .default
        )

        let draft = WordDraft(
            word: "gezellig",
            translation: "cozy",
            sampleUsage: "",
            sampleUsageTranslation: "",
            context: "",
            language: "Dutch",
            tags: []
        )
        controller.addWord(draft)

        await waitUntil(timeout: 2) {
            controller.settings.aiQuotaExceeded
        }

        XCTAssertTrue(controller.settings.aiQuotaExceeded)
    }

    @MainActor
    func testRefreshWordDetailsUpdatesStoredFields() async throws {
        let store = MockStateStore(loadStateResult: .default)
        let entry = TestFixtures.word(
            id: "w1",
            word: "tafel",
            translation: "old table",
            sample: nil,
            sampleTranslation: nil,
            context: "Cafe",
            language: "Dutch",
            createdAt: 100
        )
        let controller = AppController(
            stateStore: store,
            aiClient: makeAIClient(
                refreshWordDetails: { _, _, _, _ in
                    WordRefreshResult(
                        translation: "table",
                        sampleUsage: "De tafel staat bij het raam.",
                        sampleUsageTranslation: "The table is by the window.",
                        etymology: "Middle Dutch",
                        synonyms: ["bureau"],
                        grammar: WordGrammarInfo(
                            partOfSpeech: .noun,
                            article: "de",
                            pluralForm: "tafels",
                            diminutiveForm: "tafeltje",
                            paradigm: [
                                WordInfoField(label: "singular", value: "tafel"),
                                WordInfoField(label: "plural", value: "tafels")
                            ]
                        ),
                        exampleSentence: "De tafel staat klaar.",
                        exampleClauses: ["aan tafel", "onder de tafel"]
                    )
                }
            ),
            initialState: TestFixtures.state(vocab: [entry])
        )

        let refreshed = try await controller.refreshWordDetails("w1")

        XCTAssertEqual(refreshed.translation, "table")
        XCTAssertEqual(refreshed.sampleUsage, "De tafel staat bij het raam.")
        XCTAssertEqual(refreshed.effectiveGrammar?.article, "de")
        XCTAssertEqual(refreshed.effectiveGrammar?.diminutiveForm, "tafeltje")
        XCTAssertEqual(refreshed.aiExpansion?.exampleClauses, ["aan tafel", "onder de tafel"])
        XCTAssertEqual(controller.vocab.first?.translation, "table")
        XCTAssertEqual(controller.settings.dailyAutoFillCount, 1)
    }

    @MainActor
    func testRefreshWordBookRefreshesEntriesSequentially() async throws {
        let store = MockStateStore(loadStateResult: .default)
        let first = TestFixtures.word(id: "w1", word: "tafel", translation: "old table", language: "Dutch", createdAt: 200)
        let second = TestFixtures.word(id: "w2", word: "lopen", translation: "old walk", language: "Dutch", createdAt: 100)

        let controller = AppController(
            stateStore: store,
            aiClient: makeAIClient(
                refreshWordDetails: { word, _, _, _ in
                    WordRefreshResult(
                        translation: word == "tafel" ? "table" : "walk",
                        sampleUsage: "\(word) usage",
                        sampleUsageTranslation: "\(word) usage translation",
                        etymology: "Unknown",
                        synonyms: [],
                        grammar: word == "tafel"
                            ? WordGrammarInfo(partOfSpeech: .noun, article: "de", pluralForm: "tafels")
                            : WordGrammarInfo(partOfSpeech: .verb, presentForm: "loopt", pastForm: "liep", pastParticiple: "gelopen"),
                        exampleSentence: "\(word) sentence",
                        exampleClauses: []
                    )
                }
            ),
            initialState: TestFixtures.state(vocab: [first, second])
        )

        let refreshedCount = try await controller.refreshWordBook()

        XCTAssertEqual(refreshedCount, 2)
        XCTAssertEqual(controller.vocab.first(where: { $0.id == "w1" })?.translation, "table")
        XCTAssertEqual(controller.vocab.first(where: { $0.id == "w2" })?.translation, "walk")
        XCTAssertEqual(controller.settings.dailyAutoFillCount, 2)
    }

    @MainActor
    func testWalkthroughActionsUpdateStateAndPersist() async {
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(stateStore: store, aiClient: makeAIClient(), initialState: .default)

        controller.replayWalkthrough()
        XCTAssertTrue(controller.showWalkthrough)

        controller.closeWalkthrough(goToAdd: true)

        XCTAssertFalse(controller.showWalkthrough)
        XCTAssertTrue(controller.settings.onboardingSeen)
        XCTAssertEqual(controller.currentScreen, .add)

        await waitUntil {
            await store.recordedSaves().count == 1
        }
    }

    @MainActor
    func testResetAllDataClearsStateAndShowsWalkthrough() async {
        let store = MockStateStore(loadStateResult: .default)
        var seededSettings = AppSettings.default
        seededSettings.onboardingSeen = true
        seededSettings.targetLanguage = "French"
        let state = TestFixtures.state(
            vocab: [TestFixtures.word(id: "w1", word: "bonjour", createdAt: 100)],
            settings: seededSettings,
            recentEchos: [
                EchoStory(
                    id: "e1",
                    language: "French",
                    sourceStory: "Bonjour!",
                    englishStory: "Hello!",
                    selectedWordIDs: ["w1"],
                    selectedWords: ["bonjour"],
                    createdAt: 100
                )
            ],
            favoriteEchos: []
        )
        let controller = AppController(stateStore: store, aiClient: makeAIClient(), initialState: state)

        controller.resetAllData()

        await waitUntil {
            await store.recordedSaves().count == 1
        }

        XCTAssertTrue(controller.vocab.isEmpty)
        XCTAssertTrue(controller.recentEchos.isEmpty)
        XCTAssertTrue(controller.favoriteEchos.isEmpty)
        XCTAssertEqual(controller.settings, .default)
        XCTAssertTrue(controller.showWalkthrough)
        XCTAssertEqual(controller.currentScreen, .dashboard)
    }

    @MainActor
    func testMarkAIQuotaExceededPersists() async {
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(stateStore: store, aiClient: makeAIClient(), initialState: .default)

        controller.markAIQuotaExceeded()

        await waitUntil {
            await store.recordedSaves().count == 1
        }
        XCTAssertTrue(controller.settings.aiQuotaExceeded)
    }

    @MainActor
    func testExportAllKnotsProducesStructuredJSONFile() async throws {
        let store = MockStateStore(loadStateResult: .default)
        let favoriteEcho = EchoStory(
            id: "echo-1",
            language: "Norwegian",
            sourceStory: "Det var koselig.",
            englishStory: "It was cozy.",
            selectedWordIDs: ["n1"],
            selectedWords: ["koselig"],
            createdAt: 200
        )
        let state = TestFixtures.state(
            vocab: [
                TestFixtures.word(id: "n1", word: "koselig", translation: "cozy", context: "Home", language: "Norwegian", createdAt: 100),
                TestFixtures.word(id: "d1", word: "gezellig", translation: "cozy", context: "Cafe", language: "Dutch", createdAt: 200)
            ],
            settings: .default,
            favoriteEchos: [favoriteEcho]
        )

        let controller = AppController(stateStore: store, aiClient: makeAIClient(), initialState: state)
        guard let url = controller.exportAllKnots() else {
            XCTFail("Expected export URL")
            return
        }
        defer { try? FileManager.default.removeItem(at: url) }

        let data = try Data(contentsOf: url)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let format = json?["format"] as? String
        let summary = json?["summary"] as? [String: Any]
        let totalKnots = summary?["totalKnots"] as? Int
        let totalFavoriteEchos = summary?["totalFavoriteEchos"] as? Int
        let knots = json?["knots"] as? [[String: Any]]
        let echoes = json?["echoes"] as? [String: Any]
        let favorites = echoes?["favorites"] as? [[String: Any]]

        XCTAssertEqual(format, "echoknot.export.v2")
        XCTAssertEqual(totalKnots, 2)
        XCTAssertEqual(totalFavoriteEchos, 1)
        XCTAssertEqual(knots?.count, 2)
        XCTAssertEqual(favorites?.count, 1)
    }

    @MainActor
    func testExportAllKnotsPDFProducesReadablePDFFile() async throws {
        let store = MockStateStore(loadStateResult: .default)
        let state = TestFixtures.state(
            vocab: [
                TestFixtures.word(id: "n1", word: "koselig", translation: "cozy", context: "Home", language: "Norwegian", createdAt: 100)
            ],
            settings: .default
        )
        let controller = AppController(stateStore: store, aiClient: makeAIClient(), initialState: state)
        guard let url = controller.exportAllKnotsPDF() else {
            XCTFail("Expected PDF export URL")
            return
        }
        defer { try? FileManager.default.removeItem(at: url) }

        let data = try Data(contentsOf: url)
        let signature = String(data: data.prefix(4), encoding: .ascii)

        XCTAssertEqual(url.pathExtension.lowercased(), "pdf")
        XCTAssertEqual(signature, "%PDF")
    }

    @MainActor
    func testFlushPersistenceSavesSynchronously() async {
        let entry = TestFixtures.word(id: "1", word: "flush", createdAt: 1)
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(
            stateStore: store,
            aiClient: makeAIClient(),
            initialState: TestFixtures.state(vocab: [entry])
        )

        await controller.flushPersistence()
        let saves = await store.recordedSaves()
        XCTAssertEqual(saves.count, 1)
        XCTAssertEqual(saves.first?.state.vocab.first?.word, "flush")
    }

    @MainActor
    func testSaveGeneratedEchoKeepsOnlyRecentFiveAndPersists() async {
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(stateStore: store, aiClient: makeAIClient(), initialState: .default)
        let word = TestFixtures.word(id: "w1", word: "koselig", language: "Norwegian", createdAt: 1)

        controller.saveGeneratedEcho(story: "Story A\n\nEnglish:\nA", language: "Norwegian", selectedWords: [word])
        controller.saveGeneratedEcho(story: "Story B\n\nEnglish:\nB", language: "Norwegian", selectedWords: [word])
        controller.saveGeneratedEcho(story: "Story C\n\nEnglish:\nC", language: "Norwegian", selectedWords: [word])
        controller.saveGeneratedEcho(story: "Story D\n\nEnglish:\nD", language: "Norwegian", selectedWords: [word])
        controller.saveGeneratedEcho(story: "Story E\n\nEnglish:\nE", language: "Norwegian", selectedWords: [word])
        controller.saveGeneratedEcho(story: "Story F\n\nEnglish:\nF", language: "Norwegian", selectedWords: [word])

        await waitUntil {
            await store.recordedSaves().count >= 6
        }

        XCTAssertEqual(controller.recentEchos.count, 5)
        XCTAssertEqual(controller.recentEchos.map(\.sourceStory), ["Story F", "Story E", "Story D", "Story C", "Story B"])
    }

    @MainActor
    func testToggleFavoriteEchoAllowsMaxFive() async {
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(stateStore: store, aiClient: makeAIClient(), initialState: .default)
        let word = TestFixtures.word(id: "w1", word: "koselig", language: "Norwegian", createdAt: 1)

        var echoes: [EchoStory] = []
        for index in 0..<6 {
            let echo = controller.saveGeneratedEcho(
                story: "Story \(index)\n\nEnglish:\n\(index)",
                language: "Norwegian",
                selectedWords: [word]
            )
            echoes.append(echo)

            if index < 5 {
                XCTAssertTrue(controller.toggleFavoriteEcho(id: echo.id))
            }
        }

        XCTAssertFalse(controller.toggleFavoriteEcho(id: echoes[5].id))
        XCTAssertEqual(controller.favoriteEchos.count, 5)
    }

    @MainActor
    func testDeleteEchoRemovesFromRecentAndFavoritesAndPersists() async {
        let echo = EchoStory(
            id: "e1",
            language: "Norwegian",
            sourceStory: "Det var koselig.",
            englishStory: "It was cozy.",
            selectedWordIDs: ["w1"],
            selectedWords: ["koselig"],
            createdAt: 10
        )
        let other = EchoStory(
            id: "e2",
            language: "Dutch",
            sourceStory: "Het was gezellig.",
            englishStory: "It was cozy.",
            selectedWordIDs: ["w2"],
            selectedWords: ["gezellig"],
            createdAt: 20
        )
        let initial = TestFixtures.state(vocab: [], settings: .default, recentEchos: [other, echo], favoriteEchos: [echo])
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(stateStore: store, aiClient: makeAIClient(), initialState: initial)

        controller.deleteEcho(id: "e1")

        await waitUntil {
            await store.recordedSaves().count == 1
        }

        XCTAssertEqual(controller.recentEchos.map(\.id), ["e2"])
        XCTAssertTrue(controller.favoriteEchos.isEmpty)
    }

    @MainActor
    func testDeleteAllEchosClearsRecentAndFavoritesAndPersists() async {
        let echo = EchoStory(
            id: "e1",
            language: "Norwegian",
            sourceStory: "Det var koselig.",
            englishStory: "It was cozy.",
            selectedWordIDs: ["w1"],
            selectedWords: ["koselig"],
            createdAt: 10
        )
        let initial = TestFixtures.state(vocab: [], settings: .default, recentEchos: [echo], favoriteEchos: [echo])
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(stateStore: store, aiClient: makeAIClient(), initialState: initial)

        controller.deleteAllEchos()

        await waitUntil {
            await store.recordedSaves().count == 1
        }

        XCTAssertTrue(controller.recentEchos.isEmpty)
        XCTAssertTrue(controller.favoriteEchos.isEmpty)
    }

}
