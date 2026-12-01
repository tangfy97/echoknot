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

        func currentEntitlementJWS() async -> String? { nil }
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

    private static func quota(enrichUsed: Int = 0, echoUsed: Int = 0, tier: String = "free") -> AIQuotaStatus {
        let limits = tier == "premium" ? (200, 30) : (30, 10)
        return AIQuotaStatus(
            tier: tier,
            enrich: .init(used: enrichUsed, limit: limits.0, remaining: limits.0 - enrichUsed),
            echo: .init(used: echoUsed, limit: limits.1, remaining: limits.1 - echoUsed)
        )
    }

    private func makeGateway(
        enrich: @escaping @Sendable (_ word: String, _ language: String, _ locale: AppLocale, _ level: AppProficiencyLevel) async throws -> (EnrichResult, AIQuotaStatus?) = { _, _, _, _ in
            (EnrichResult(translation: "cozy", sampleUsage: "Example usage", sampleUsageTranslation: "Example usage translation"), nil)
        },
        generateEcho: @escaping @Sendable (_ words: [String], _ language: String, _ locale: AppLocale, _ level: AppProficiencyLevel, _ sentences: Int) async throws -> (EchoResult, AIQuotaStatus?) = { _, _, _, _, _ in
            (EchoResult(story: "Story", translation: "Translation"), nil)
        },
        fetchQuota: @escaping @Sendable () async throws -> AIQuotaStatus = { AppControllerTests.quota() }
    ) -> AIGateway {
        AIGateway(enrich: enrich, generateEcho: generateEcho, fetchQuota: fetchQuota)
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
    func testQuotaComesFromTheServer() async {
        let controller = AppController(
            stateStore: MockStateStore(loadStateResult: .default),
            aiGateway: makeGateway(fetchQuota: { AppControllerTests.quota(enrichUsed: 29, echoUsed: 9) }),
            premiumService: MockPremiumService(currentState: .freeTier(nil)),
            initialState: .default
        )

        controller.refreshAIQuota()
        await waitUntil { controller.aiQuota != nil }

        XCTAssertEqual(controller.dailyAutoFillLimit, 30)
        XCTAssertEqual(controller.remainingDailyAutoFills, 1)
        XCTAssertEqual(controller.remainingDailyEchos, 1)
    }

    @MainActor
    func testLimitsFollowTheTierUntilTheServerAnswers() {
        let free = AppController(
            stateStore: MockStateStore(loadStateResult: .default),
            aiGateway: makeGateway(),
            premiumService: MockPremiumService(currentState: .freeTier(nil)),
            initialState: .default
        )
        XCTAssertEqual(free.remainingDailyAutoFills, AppSettings.freeDailyAutoFillLimit)
        XCTAssertEqual(free.remainingDailyEchos, AppSettings.freeDailyEchoLimit)

        let premium = AppController(
            stateStore: MockStateStore(loadStateResult: .default),
            aiGateway: makeGateway(),
            premiumService: MockPremiumService(currentState: .premium(nil)),
            initialState: .default
        )
        XCTAssertEqual(premium.dailyAutoFillLimit, AppSettings.premiumDailyAutoFillLimit)
        XCTAssertEqual(premium.dailyEchoLimit, AppSettings.premiumDailyEchoLimit)
    }

    @MainActor
    func testQuotaExceededKeepsTheServersNumbers() async {
        let controller = AppController(
            stateStore: MockStateStore(loadStateResult: .default),
            aiGateway: makeGateway(enrich: { _, _, _, _ in
                throw AIRequestError.quotaExceeded(AppControllerTests.quota(enrichUsed: 30))
            }),
            initialState: .default
        )

        do {
            _ = try await controller.enrich(word: "fiets", language: "Dutch")
            XCTFail("Expected quotaExceeded")
        } catch {
            XCTAssertEqual(error as? AIRequestError, .quotaExceeded(AppControllerTests.quota(enrichUsed: 30)))
        }
        XCTAssertEqual(controller.remainingDailyAutoFills, 0)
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
    func testStartDoesNotCallTheAIServer() async {
        let calls = AICallCounter()
        let controller = AppController(
            stateStore: MockStateStore(loadStateResult: .default),
            aiGateway: makeGateway(fetchQuota: {
                await calls.increment()
                return AppControllerTests.quota()
            })
        )

        controller.start()
        try? await Task.sleep(nanoseconds: 200_000_000)

        let count = await calls.value
        XCTAssertEqual(count, 0)
        XCTAssertNil(controller.aiQuota)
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
    func testAddWordKeepsAutoFillDetailsWithoutAnotherAICall() async {
        let store = MockStateStore(loadStateResult: .default)
        let aiCalls = AICallCounter()
        let controller = AppController(
            stateStore: store,
            aiGateway: makeGateway(
                enrich: { _, _, _, _ in
                    await aiCalls.increment()
                    throw AIRequestError.unavailable
                },
                generateEcho: { _, _, _, _, _ in
                    await aiCalls.increment()
                    throw AIRequestError.unavailable
                }
            ),
            initialState: .default
        )

        let draft = WordDraft(
            word: "koselig",
            translation: "cozy",
            sampleUsage: "Det er koselig her.",
            sampleUsageTranslation: "It is cozy here.",
            context: "Home",
            language: "Norwegian",
            tags: [],
            aiExpansion: WordEntry.AIExpansion(exampleSentence: "Det er koselig her.", etymology: "Old Norse", synonyms: ["hyggelig"])
        )
        controller.addWord(draft)

        await waitUntil(timeout: 2) {
            await store.recordedSaves().count >= 1
        }
        try? await Task.sleep(nanoseconds: 200_000_000)

        XCTAssertEqual(controller.vocab.first?.word, "koselig")
        XCTAssertEqual(controller.vocab.first?.aiExpansion?.synonyms, ["hyggelig"])
        XCTAssertEqual(controller.vocab.first?.aiExpansion?.etymology, "Old Norse")
        let callCount = await aiCalls.value
        XCTAssertEqual(callCount, 0)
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
            aiGateway: makeGateway(
                enrich: { _, _, _, _ in
                    (
                        EnrichResult(
                            translation: "table",
                            sampleUsage: "De tafel staat bij het raam.",
                            sampleUsageTranslation: "The table is by the window.",
                            exampleClauses: ["aan tafel", "onder de tafel"],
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
                            )
                        ),
                        AppControllerTests.quota(enrichUsed: 1)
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
        XCTAssertEqual(refreshed.context, "Cafe")
        XCTAssertEqual(controller.vocab.first?.translation, "table")
        XCTAssertEqual(controller.aiQuota?.enrich.used, 1)
    }

    @MainActor
    func testRefreshWordBookRefreshesEntriesSequentially() async throws {
        let store = MockStateStore(loadStateResult: .default)
        let first = TestFixtures.word(id: "w1", word: "tafel", translation: "old table", language: "Dutch", createdAt: 200)
        let second = TestFixtures.word(id: "w2", word: "lopen", translation: "old walk", language: "Dutch", createdAt: 100)

        let controller = AppController(
            stateStore: store,
            aiGateway: makeGateway(
                enrich: { word, _, _, _ in
                    (
                        EnrichResult(
                            translation: word == "tafel" ? "table" : "walk",
                            sampleUsage: "\(word) usage",
                            sampleUsageTranslation: "\(word) usage translation",
                            grammar: word == "tafel"
                                ? WordGrammarInfo(partOfSpeech: .noun, article: "de", pluralForm: "tafels")
                                : WordGrammarInfo(partOfSpeech: .verb, presentForm: "loopt", pastForm: "liep", pastParticiple: "gelopen")
                        ),
                        nil
                    )
                }
            ),
            initialState: TestFixtures.state(vocab: [first, second])
        )

        let refreshedCount = try await controller.refreshWordBook()

        XCTAssertEqual(refreshedCount, 2)
        XCTAssertEqual(controller.vocab.first(where: { $0.id == "w1" })?.translation, "table")
        XCTAssertEqual(controller.vocab.first(where: { $0.id == "w2" })?.translation, "walk")
    }

    @MainActor
    func testWalkthroughActionsUpdateStateAndPersist() async {
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(stateStore: store, aiGateway: makeGateway(), initialState: .default)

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
        let controller = AppController(stateStore: store, aiGateway: makeGateway(), initialState: state)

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

        let controller = AppController(stateStore: store, aiGateway: makeGateway(), initialState: state)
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
        let controller = AppController(stateStore: store, aiGateway: makeGateway(), initialState: state)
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
            aiGateway: makeGateway(),
            initialState: TestFixtures.state(vocab: [entry])
        )

        await controller.flushPersistence()
        let saves = await store.recordedSaves()
        XCTAssertEqual(saves.count, 1)
        XCTAssertEqual(saves.first?.state.vocab.first?.word, "flush")
    }

    @MainActor
    func testSaveEchoKeepsOnlyRecentFiveAndPersists() async {
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(stateStore: store, aiGateway: makeGateway(), initialState: .default)
        let word = TestFixtures.word(id: "w1", word: "koselig", language: "Norwegian", createdAt: 1)

        for letter in ["A", "B", "C", "D", "E", "F"] {
            controller.saveEcho(story: "Story \(letter)", translation: letter, language: "Norwegian", selectedWords: [word])
        }

        await waitUntil {
            await store.recordedSaves().count >= 6
        }

        XCTAssertEqual(controller.recentEchos.count, 5)
        XCTAssertEqual(controller.recentEchos.map(\.sourceStory), ["Story F", "Story E", "Story D", "Story C", "Story B"])
        XCTAssertEqual(controller.recentEchos.first?.englishStory, "F")
    }

    @MainActor
    func testGenerateEchoSendsAtMostEightWordsAndSavesTheStory() async throws {
        let sentWords = WordsRecorder()
        let controller = AppController(
            stateStore: MockStateStore(loadStateResult: .default),
            aiGateway: makeGateway(generateEcho: { words, _, _, _, sentences in
                await sentWords.record(words, sentences)
                return (EchoResult(story: "Het regent.", translation: "It rains."), AppControllerTests.quota(echoUsed: 1))
            }),
            initialState: .default
        )
        let words = (1...10).map { TestFixtures.word(id: "w\($0)", word: "woord\($0)", createdAt: Int64($0)) }

        let echo = try await controller.generateEcho(words: words, language: "Dutch")

        let recorded = await sentWords.value
        XCTAssertEqual(recorded?.words.count, 8)
        XCTAssertEqual(recorded?.sentences, AppSettings.default.echoSentenceLimit)
        XCTAssertEqual(echo.sourceStory, "Het regent.")
        XCTAssertEqual(echo.englishStory, "It rains.")
        XCTAssertEqual(echo.selectedWordIDs.count, 8)
        XCTAssertEqual(controller.recentEchos.first?.id, echo.id)
        XCTAssertEqual(controller.aiQuota?.echo.used, 1)
    }

    @MainActor
    func testToggleFavoriteEchoAllowsMaxFive() async {
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(stateStore: store, aiGateway: makeGateway(), initialState: .default)
        let word = TestFixtures.word(id: "w1", word: "koselig", language: "Norwegian", createdAt: 1)

        var echoes: [EchoStory] = []
        for index in 0..<6 {
            let echo = controller.saveEcho(
                story: "Story \(index)",
                translation: "\(index)",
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
        let controller = AppController(stateStore: store, aiGateway: makeGateway(), initialState: initial)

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
        let controller = AppController(stateStore: store, aiGateway: makeGateway(), initialState: initial)

        controller.deleteAllEchos()

        await waitUntil {
            await store.recordedSaves().count == 1
        }

        XCTAssertTrue(controller.recentEchos.isEmpty)
        XCTAssertTrue(controller.favoriteEchos.isEmpty)
    }

}

private actor AICallCounter {
    private(set) var value = 0
    func increment() { value += 1 }
}

private actor WordsRecorder {
    private(set) var value: (words: [String], sentences: Int)?
    func record(_ words: [String], _ sentences: Int) { value = (words, sentences) }
}
