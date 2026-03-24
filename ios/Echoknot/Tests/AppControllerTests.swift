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
        isQuotaExceededError: @escaping @Sendable (_ error: Error) -> Bool = { error in
            (error as? AIServiceError)?.code == .quotaExceeded
        }
    ) -> AIClient {
        AIClient(expandWord: expandWord, isQuotaExceededError: isQuotaExceededError)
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
    func testSaveGeneratedEchoKeepsOnlyRecentThreeAndPersists() async {
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(stateStore: store, aiClient: makeAIClient(), initialState: .default)
        let word = TestFixtures.word(id: "w1", word: "koselig", language: "Norwegian", createdAt: 1)

        controller.saveGeneratedEcho(story: "Story A\n\nEnglish:\nA", language: "Norwegian", selectedWords: [word])
        controller.saveGeneratedEcho(story: "Story B\n\nEnglish:\nB", language: "Norwegian", selectedWords: [word])
        controller.saveGeneratedEcho(story: "Story C\n\nEnglish:\nC", language: "Norwegian", selectedWords: [word])
        controller.saveGeneratedEcho(story: "Story D\n\nEnglish:\nD", language: "Norwegian", selectedWords: [word])

        await waitUntil {
            await store.recordedSaves().count >= 4
        }

        XCTAssertEqual(controller.recentEchos.count, 3)
        XCTAssertEqual(controller.recentEchos.map(\.sourceStory), ["Story D", "Story C", "Story B"])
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

    @MainActor
    func testSaveEchoLabRunPersistsAndCapsHistory() async {
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(stateStore: store, aiClient: makeAIClient(), initialState: .default)
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)

        for index in 0..<35 {
            let sentence = EchoLabSentence(
                id: "s\(index)",
                dutch: "Zin \(index)",
                english: "Sentence \(index)",
                cefr: .a2,
                topic: "business",
                clipStartSec: nil,
                clipEndSec: nil,
                createdAt: nowMs + Int64(index)
            )
            let run = EchoLabRun(
                id: "run-\(index)",
                request: EchoLabRequest(
                    sourceKind: .text,
                    sentenceCount: 20,
                    cefr: .a2,
                    topic: "business",
                    createdAt: nowMs + Int64(index)
                ),
                sentences: [sentence],
                createdAt: nowMs + Int64(index)
            )
            controller.saveEchoLabRun(run)
        }

        await waitUntil {
            await store.recordedSaves().count >= 35
        }

        XCTAssertEqual(controller.echoLabRuns.count, 30)
        XCTAssertEqual(controller.echoLabRuns.first?.id, "run-34")
    }

    @MainActor
    func testSaveEchoLabSentenceDeduplicatesByFingerprint() async {
        let store = MockStateStore(loadStateResult: .default)
        let controller = AppController(stateStore: store, aiClient: makeAIClient(), initialState: .default)
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)

        let first = EchoLabSentence(
            id: "a",
            dutch: "Dit is een zin.",
            english: "This is a sentence.",
            cefr: .a2,
            topic: "news",
            clipStartSec: nil,
            clipEndSec: nil,
            createdAt: nowMs
        )
        let duplicate = EchoLabSentence(
            id: "b",
            dutch: " Dit is een zin. ",
            english: "This is a sentence.",
            cefr: .a2,
            topic: "news",
            clipStartSec: nil,
            clipEndSec: nil,
            createdAt: nowMs + 1
        )

        controller.saveEchoLabSentenceToLibrary(first)
        controller.saveEchoLabSentenceToLibrary(duplicate)

        await waitUntil {
            await store.recordedSaves().count >= 1
        }

        XCTAssertEqual(controller.echoLabLibrary.count, 1)
    }
}
