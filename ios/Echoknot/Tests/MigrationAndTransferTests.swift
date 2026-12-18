import XCTest
@testable import Echoknot

@MainActor
final class MigrationAndTransferTests: XCTestCase {
    private func legacyState() -> PersistedState {
        var settings = AppSettings.default
        settings.targetLanguage = "Swedish"
        settings.onboardingSeen = true
        settings.proficiencyLevel = .advancedC1
        settings.echoSentenceLimit = 12
        settings.themeMode = .dark
        var entry = TestFixtures.word(
            id: "w1", word: "lagom", translation: "just right",
            sample: "Det är lagom.", context: "Fika", language: "Swedish",
            createdAt: 1_700_000_000_123, tags: ["fika"],
            grammar: WordGrammarInfo(partOfSpeech: .adjective)
        )
        entry.aiExpansion = WordEntry.AIExpansion(exampleSentence: "x", etymology: "Old Norse", synonyms: ["lämplig"], exampleClauses: ["lagom mycket"])
        let placeholder = TestFixtures.word(id: "w2", word: "fika", translation: "...", language: "Klingon", createdAt: 1_700_000_100_000)
        let story = EchoStory(id: "e1", language: "Swedish", sourceStory: "Det var lagom.", englishStory: "It was just right.", selectedWordIDs: ["w1"], selectedWords: ["lagom"], createdAt: 1_700_000_200_000)
        return TestFixtures.state(vocab: [entry, placeholder], settings: settings, recentEchos: [story], favoriteEchos: [story])
    }

    func testConvertsOneXState() {
        let result = LegacyConverter.convert(legacyState())

        let lagom = result.knots.first { $0.id == "w1" }
        XCTAssertEqual(lagom?.language, .swedish)
        XCTAssertEqual(lagom?.example, "Det är lagom.")
        XCTAssertEqual(lagom?.context, "Fika")
        XCTAssertEqual(lagom?.tags, ["fika"])
        XCTAssertEqual(lagom?.details?.etymology, "Old Norse")
        XCTAssertEqual(lagom?.details?.exampleClauses, ["lagom mycket"])
        XCTAssertEqual(lagom?.grammar?.partOfSpeech, .adjective)
        XCTAssertEqual(lagom?.createdAt.millis, 1_700_000_000_123)

        let fika = result.knots.first { $0.id == "w2" }
        XCTAssertEqual(fika?.translation, "", "the 1.x placeholder is not a meaning")
        XCTAssertEqual(fika?.language, .swedish, "unknown languages fall back to the learning language")

        XCTAssertEqual(result.echoes.count, 1, "a story in both recent and favorites is one story")
        XCTAssertEqual(result.echoes.first?.isFavorite, true)
        XCTAssertEqual(result.echoes.first?.translation, "It was just right.")

        XCTAssertEqual(result.preferences.learningLanguage, .swedish)
        XCTAssertEqual(result.preferences.level, .advancedC1)
        XCTAssertEqual(result.preferences.echoSentences, 10)
        XCTAssertEqual(result.preferences.theme, .dark)
        XCTAssertTrue(result.preferences.onboardingCompleted)
        XCTAssertEqual(result.preferences.aiConsent, .undecided, "1.x users are asked once")
    }

    func testOnDeviceMigrationRunsOnce() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let legacy = AppStorage(userDefaults: isolatedUserDefaults(), baseDirectoryURL: directory)
        await legacy.saveAppState(legacyState(), sequence: 1)
        let library = makeLibrary()

        await LegacyMigration.runIfNeeded(store: library, legacy: legacy)
        XCTAssertEqual(library.knots.count, 2)
        XCTAssertEqual(try library.database.dirtyRecords().knots.count, 2, "migrated knots go to the backup")

        library.deleteKnots(ids: ["w1"])
        await LegacyMigration.runIfNeeded(store: library, legacy: legacy)
        XCTAssertNil(library.knot(id: "w1"), "a second run must not bring deleted knots back")

        let leftover = await legacy.loadAppState()
        XCTAssertTrue(leftover.vocab.isEmpty, "the 1.x copy is erased, so deleted knots don't linger on disk")
    }

    func testExportImportRoundTrip() throws {
        let source = makeLibrary(now: SteppingClock().next)
        source.addKnot(Knot(word: "fiets", language: .dutch, translation: "bicycle", tags: ["travel"]))
        source.addEcho(Echo(language: .dutch, story: "Ik fiets.", translation: "I cycle.", knotIDs: [], words: ["fiets"]))
        let data = try LibraryTransfer.exportJSON(knots: source.knots, echoes: source.echoes, preferences: source.preferences)

        let target = makeLibrary()
        let summary = try target.importExport(data)
        XCTAssertEqual(summary, .init(knots: 1, echoes: 1))
        XCTAssertEqual(target.knots.first?.tags, ["travel"])

        let again = try target.importExport(data)
        XCTAssertEqual(again, .init(knots: 0, echoes: 0), "importing twice adds nothing")
    }

    func testImportsTheOneXExport() throws {
        let json = """
        {"format":"echoknot.export.v2","exportedAt":"2026-05-01T10:00:00Z",
         "knots":[{"id":"k1","language":"Dutch","word":"fiets","translation":"bicycle","sampleUsage":"Ik fiets.","tags":[],"capturedAtMs":1700000000000,"capturedAtISO8601":"x","aiContext":{"exampleSentence":"","synonyms":["rijwiel"]}}],
         "echoes":{"recent":[{"id":"e1","language":"Dutch","sourceStory":"Verhaal","englishStory":"Story","selectedWordIDs":["k1"],"selectedWords":["fiets"],"createdAtMs":1700000000500,"createdAtISO8601":"x"}],"favorites":[]}}
        """
        let library = makeLibrary()
        let summary = try library.importExport(Data(json.utf8))

        XCTAssertEqual(summary, .init(knots: 1, echoes: 1))
        XCTAssertEqual(library.knot(id: "k1")?.example, "Ik fiets.")
        XCTAssertEqual(library.knot(id: "k1")?.details?.synonyms, ["rijwiel"])
    }

    func testRejectsOtherFiles() {
        let library = makeLibrary()
        XCTAssertThrowsError(try library.importExport(Data(#"{"hello":"world"}"#.utf8))) { error in
            XCTAssertEqual(error as? LibraryTransfer.ImportError, .unreadable)
        }
    }

    func testPDFExportRenders() {
        let data = LibraryTransfer.exportPDF(knots: [Knot(word: "fiets", language: .dutch, translation: "bicycle", example: "Ik fiets.")])
        XCTAssertTrue(data.starts(with: Data("%PDF".utf8)))
    }

    func testAnkiExportQuotesFieldsAndSkipsWordsWithoutMeaning() throws {
        let knots = [
            Knot(word: "fiets", language: .dutch, translation: "bicycle, bike", example: "Ik zeg \"fiets\".", tags: ["on the way"]),
            Knot(word: "gezellig", language: .dutch),
            Knot(word: "huis", language: .dutch, translation: "house", deletedAt: .now),
        ]
        let text = try XCTUnwrap(String(data: LibraryTransfer.exportAnki(knots: knots), encoding: .utf8))
        let lines = text.split(separator: "\n").map(String.init)
        XCTAssertEqual(lines.filter { $0.hasPrefix("#") }.count, 5)
        XCTAssertTrue(lines.contains("#deck:Echoknot"))
        let rows = lines.filter { !$0.hasPrefix("#") }
        XCTAssertEqual(rows, [#"fiets,"bicycle, bike","Ik zeg ""fiets"".",,,echoknot nl on_the_way"#])
    }
}
