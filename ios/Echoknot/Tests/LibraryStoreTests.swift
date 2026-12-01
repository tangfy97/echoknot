import XCTest
@testable import Echoknot

@MainActor
final class LibraryStoreTests: XCTestCase {
    func testAddUpdateDeleteKeepsTombstoneAndMarksDirty() throws {
        let clock = SteppingClock()
        let library = makeLibrary(now: clock.next)

        let knot = library.addKnot(Knot(word: "  fiets ", language: .dutch))
        XCTAssertEqual(knot.word, "fiets")
        XCTAssertEqual(library.knots.map(\.id), [knot.id])

        var edited = knot
        edited.translation = "bicycle"
        library.updateKnot(edited)
        XCTAssertEqual(library.knot(id: knot.id)?.translation, "bicycle")
        XCTAssertGreaterThan(library.knot(id: knot.id)!.updatedAt, knot.updatedAt)

        library.deleteKnots(ids: [knot.id])
        XCTAssertTrue(library.knots.isEmpty)
        XCTAssertNil(library.knot(id: knot.id))

        let dirty = try library.database.dirtyRecords()
        XCTAssertEqual(dirty.knots.count, 1)
        XCTAssertNotNil(dirty.knots.first?.deletedAt, "the deletion itself must sync")
    }

    func testDataSurvivesReopening() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("library.sqlite")
        do {
            let library = LibraryStore(database: try LibraryDatabase(url: url))
            library.addKnot(Knot(word: "gezellig", language: .dutch, translation: "cozy"))
            library.updatePreferences { $0.learningLanguage = .swedish }
        }
        let reopened = LibraryStore(database: try LibraryDatabase(url: url))
        XCTAssertEqual(reopened.knots.first?.translation, "cozy")
        XCTAssertEqual(reopened.preferences.learningLanguage, .swedish)
    }

    func testEditDuringUploadStaysQueued() throws {
        let clock = SteppingClock()
        let library = makeLibrary(now: clock.next)
        let knot = library.addKnot(Knot(word: "fiets", language: .dutch))

        let uploading = try library.database.dirtyRecords()
        var edited = knot
        edited.translation = "bicycle"
        library.updateKnot(edited) // lands while the upload is in flight
        try library.database.markPushed(uploading)

        let stillDirty = try library.database.dirtyRecords()
        XCTAssertEqual(stillDirty.knots.map(\.translation), ["bicycle"])
    }

    func testMergeKeepsTheNewerRecord() {
        let clock = SteppingClock()
        let library = makeLibrary(now: clock.next)
        let local = library.addKnot(Knot(word: "fiets", language: .dutch, translation: "local"))

        var older = local
        older.translation = "older"
        older.updatedAt = local.updatedAt.addingTimeInterval(-10)
        library.merge(knots: [older], echoes: [], preferences: nil)
        XCTAssertEqual(library.knot(id: local.id)?.translation, "local")

        var newer = local
        newer.translation = "newer"
        newer.updatedAt = local.updatedAt.addingTimeInterval(10)
        library.merge(knots: [newer], echoes: [], preferences: nil)
        XCTAssertEqual(library.knot(id: local.id)?.translation, "newer")

        var deleted = newer
        deleted.deletedAt = newer.updatedAt.addingTimeInterval(5)
        deleted.updatedAt = deleted.deletedAt!
        library.merge(knots: [deleted], echoes: [], preferences: nil)
        XCTAssertNil(library.knot(id: local.id))
    }

    func testMergedRemoteRecordsAreNotUploadedAgain() throws {
        let library = makeLibrary()
        library.merge(knots: [Knot(word: "hej", language: .swedish)], echoes: [], preferences: nil)
        XCTAssertTrue(try library.database.dirtyRecords().knots.isEmpty)
    }

    func testFavoriteAndDeleteEcho() {
        let clock = SteppingClock()
        let library = makeLibrary(now: clock.next)
        let echo = library.addEcho(Echo(language: .dutch, story: "Het regent.", translation: "It rains.", knotIDs: [], words: []))

        library.setFavorite(true, echoID: echo.id)
        XCTAssertEqual(library.echoes.first?.isFavorite, true)

        library.deleteEchoes(ids: [echo.id])
        XCTAssertTrue(library.echoes.isEmpty)
    }

    func testDeleteEverythingResetsPreferences() {
        let library = makeLibrary(now: SteppingClock().next)
        library.addKnot(Knot(word: "fiets", language: .dutch))
        library.updatePreferences {
            $0.onboardingCompleted = true
            $0.learningLanguage = .german
        }

        library.deleteEverything()

        XCTAssertTrue(library.knots.isEmpty)
        XCTAssertFalse(library.preferences.onboardingCompleted)
        XCTAssertEqual(library.preferences.learningLanguage, .dutch)
    }

    func testLocalChangesNotifySync() {
        let library = makeLibrary()
        var notifications = 0
        library.onLocalChange = { notifications += 1 }
        library.addKnot(Knot(word: "a", language: .dutch))
        library.updatePreferences { $0.level = .advancedC1 }
        library.updatePreferences { $0.level = .advancedC1 } // no change, no notification
        XCTAssertEqual(notifications, 2)
    }
}

final class KnotTests: XCTestCase {
    func testDisplayWordAddsArticleForNouns() {
        var knot = Knot(word: "fiets", language: .dutch, grammar: WordGrammarInfo(partOfSpeech: .noun, article: "de"))
        XCTAssertEqual(knot.displayWord, "de fiets")
        knot.grammar?.partOfSpeech = .verb
        XCTAssertEqual(knot.displayWord, "fiets")
        let french = Knot(word: "ami", language: .french, grammar: WordGrammarInfo(partOfSpeech: .noun, article: "l'"))
        XCTAssertEqual(french.displayWord, "l'ami")
    }

    func testApplyFillsOnlyEmptyFieldsUnlessOverwriting() {
        var knot = Knot(word: "fiets", language: .dutch, translation: "bike (mine)", context: "Station")
        let result = EnrichResult(
            translation: "bicycle",
            sampleUsage: "Ik neem de fiets.",
            sampleUsageTranslation: "I take the bike.",
            exampleClauses: ["op de fiets"],
            etymology: "Unknown",
            synonyms: ["rijwiel"],
            grammar: WordGrammarInfo(partOfSpeech: .noun, article: "De")
        )

        knot.apply(result, overwrite: false)
        XCTAssertEqual(knot.translation, "bike (mine)")
        XCTAssertEqual(knot.example, "Ik neem de fiets.")
        XCTAssertEqual(knot.grammar?.article, "de")
        XCTAssertEqual(knot.details?.synonyms, ["rijwiel"])
        XCTAssertEqual(knot.context, "Station")

        knot.apply(result, overwrite: true)
        XCTAssertEqual(knot.translation, "bicycle")
        XCTAssertEqual(knot.context, "Station")
    }

    func testACapturedWordTakesItsDictionaryForm() {
        var knot = Knot(word: "AUtO", language: .dutch)
        let basic = EnrichResult(lemma: "auto", translation: "car", grammar: WordGrammarInfo(partOfSpeech: .noun, article: "de"))
        knot.apply(basic, overwrite: false, adoptLemma: true)
        XCTAssertEqual(knot.word, "auto")
        XCTAssertEqual(knot.displayWord, "de auto")
        XCTAssertFalse(knot.hasFullEntry)

        // Without adoptLemma (a word the learner already had), the spelling stays.
        var kept = Knot(word: "Auto", language: .dutch)
        kept.apply(basic, overwrite: false)
        XCTAssertEqual(kept.word, "Auto")
    }

    func testTheFullEntryAddsGrammarWithoutLosingTheBasics() {
        var knot = Knot(word: "auto", language: .dutch)
        knot.apply(EnrichResult(translation: "car", grammar: WordGrammarInfo(partOfSpeech: .noun, article: "de")), overwrite: false)
        let full = EnrichResult(
            translation: "automobile",
            exampleClauses: ["in de auto"],
            grammar: WordGrammarInfo(partOfSpeech: .noun, article: "het", pluralForm: "auto's")
        )
        knot.apply(full, overwrite: false)
        XCTAssertEqual(knot.translation, "car")
        XCTAssertEqual(knot.grammar?.article, "de")
        XCTAssertEqual(knot.grammar?.pluralForm, "auto's")
        XCTAssertTrue(knot.hasFullEntry)
    }

    func testLanguageCodesAndLegacyNames() {
        XCTAssertEqual(LearningLanguage(legacyName: "Chinese"), .chinese)
        XCTAssertEqual(LearningLanguage.chinese.rawValue, "zh-Hans")
        XCTAssertNil(LearningLanguage(legacyName: "Klingon"))
        XCTAssertFalse(LearningLanguage.choices(for: .english).contains(.english))
        XCTAssertFalse(LearningLanguage.choices(for: .simplifiedChinese).contains(.chinese))
    }

    func testStreakCountsConsecutiveDays() {
        let calendar = Calendar(identifier: .gregorian)
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        func daysAgo(_ n: Int) -> Knot {
            Knot(word: "w\(n)", language: .dutch, createdAt: calendar.date(byAdding: .day, value: -n, to: now)!)
        }
        XCTAssertEqual(Streak.days(for: [daysAgo(0), daysAgo(1), daysAgo(2), daysAgo(4)], now: now, calendar: calendar), 3)
        XCTAssertEqual(Streak.days(for: [daysAgo(1), daysAgo(2)], now: now, calendar: calendar), 2, "yesterday still counts")
        XCTAssertEqual(Streak.days(for: [daysAgo(2)], now: now, calendar: calendar), 0)
    }
}
