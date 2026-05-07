import XCTest
@testable import Echoknot

final class AppStorageTests: XCTestCase {
    private struct Envelope: Codable {
        let schemaVersion: Int
        let savedAtMs: Int64
        let state: PersistedState
    }

    private struct PrefixCryptor: AppStateCryptor {
        func encrypt(_ plaintext: Data) throws -> Data {
            Data(("enc:" + plaintext.base64EncodedString()).utf8)
        }

        func decrypt(_ payload: Data) throws -> Data {
            guard let text = String(data: payload, encoding: .utf8),
                  text.hasPrefix("enc:"),
                  let decoded = Data(base64Encoded: String(text.dropFirst(4))) else {
                throw AppStateCryptoError.invalidPayload
            }
            return decoded
        }
    }

    private func makeTempDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("echoknot-storage-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
        return directory
    }

    func testSaveAndLoadRoundTripFromPrimaryFile() async throws {
        let defaults = isolatedUserDefaults()
        let directory = try makeTempDirectory()
        let storage = AppStorage(userDefaults: defaults, baseDirectoryURL: directory)

        let state = TestFixtures.state(vocab: [
            TestFixtures.word(word: "gezellig", createdAt: 100),
            TestFixtures.word(word: "smakelijk", createdAt: 200)
        ])

        await storage.saveAppState(state, sequence: 1)
        let loaded = await storage.loadAppState()

        XCTAssertEqual(loaded, state)
    }

    func testSaveSequencePreventsOlderSnapshotOverwrite() async throws {
        let defaults = isolatedUserDefaults()
        let directory = try makeTempDirectory()
        let storage = AppStorage(userDefaults: defaults, baseDirectoryURL: directory)

        let oldState = TestFixtures.state(vocab: [TestFixtures.word(word: "old", createdAt: 100)])
        let newState = TestFixtures.state(vocab: [TestFixtures.word(word: "new", createdAt: 200)])

        await storage.saveAppState(newState, sequence: 2)
        await storage.saveAppState(oldState, sequence: 1)

        let loaded = await storage.loadAppState()
        XCTAssertEqual(loaded, newState)
    }

    func testLoadFallsBackToBackupWhenPrimaryIsCorrupted() async throws {
        let defaults = isolatedUserDefaults()
        let directory = try makeTempDirectory()
        let storage = AppStorage(userDefaults: defaults, baseDirectoryURL: directory)

        let first = TestFixtures.state(vocab: [TestFixtures.word(word: "first", createdAt: 100)])
        let second = TestFixtures.state(vocab: [TestFixtures.word(word: "second", createdAt: 200)])

        await storage.saveAppState(first, sequence: 1)
        await storage.saveAppState(second, sequence: 2)

        let primaryURL = directory
            .appendingPathComponent(AppStorage.storageFolderName, isDirectory: true)
            .appendingPathComponent(AppStorage.primaryFileName)
        try Data("not-valid-json".utf8).write(to: primaryURL, options: .atomic)

        let loaded = await storage.loadAppState()
        XCTAssertEqual(loaded, first)
    }

    func testLoadFallsBackToDefaultsWhenFilesMissing() async throws {
        let defaults = isolatedUserDefaults()
        let directory = try makeTempDirectory()
        let storage = AppStorage(userDefaults: defaults, baseDirectoryURL: directory)

        let state = TestFixtures.state(vocab: [TestFixtures.word(word: "fallback", createdAt: 100)])
        await storage.saveAppState(state, sequence: 1)

        let storageFolder = directory.appendingPathComponent(AppStorage.storageFolderName, isDirectory: true)
        try FileManager.default.removeItem(at: storageFolder)

        let reloadedStorage = AppStorage(userDefaults: defaults, baseDirectoryURL: directory)
        let loaded = await reloadedStorage.loadAppState()

        XCTAssertEqual(loaded, state)
    }

    func testWarmStartStateReadsEnvelopeAndLegacy() throws {
        let defaults = isolatedUserDefaults()
        let state = TestFixtures.state(vocab: [TestFixtures.word(word: "warm", createdAt: 100)])
        let envelope = Envelope(schemaVersion: 2, savedAtMs: 1234, state: state)

        let envelopeData = try JSONEncoder().encode(envelope)
        defaults.set(envelopeData, forKey: AppStorage.defaultsKey)
        defaults.set(try JSONEncoder().encode(PersistedState.default), forKey: AppStorage.legacyDefaultsKey)

        let warm = AppStorage.warmStartState(userDefaults: defaults)
        XCTAssertEqual(warm, state)
    }

    func testNormalizeInvalidTargetLanguageToDefaultLanguage() async throws {
        let defaults = isolatedUserDefaults()
        let directory = try makeTempDirectory()
        let storage = AppStorage(userDefaults: defaults, baseDirectoryURL: directory)

        var settings = AppSettings.default
        settings.targetLanguage = "UnsupportedLanguage"
        let state = PersistedState(vocab: [], settings: settings)

        await storage.saveAppState(state, sequence: 1)
        let loaded = await storage.loadAppState()

        XCTAssertEqual(loaded.settings.targetLanguage, AppSettings.default.targetLanguage)
    }

    func testNormalizeHydratesEchoSelectedWordsFromIDs() async throws {
        let defaults = isolatedUserDefaults()
        let directory = try makeTempDirectory()
        let storage = AppStorage(userDefaults: defaults, baseDirectoryURL: directory)

        let word = TestFixtures.word(id: "w1", word: "gezellig", createdAt: 10)
        let echo = EchoStory(
            id: "e1",
            language: "Dutch",
            sourceStory: "Gezellig verhaal.",
            englishStory: "Cozy story.",
            selectedWordIDs: ["w1"],
            selectedWords: [],
            createdAt: 20
        )
        let state = TestFixtures.state(vocab: [word], recentEchos: [echo])

        await storage.saveAppState(state, sequence: 1)
        let loaded = await storage.loadAppState()

        XCTAssertEqual(loaded.recentEchos.first?.selectedWords, ["gezellig"])
    }

    func testNormalizePreservesModernSettingsFields() async throws {
        let defaults = isolatedUserDefaults()
        let directory = try makeTempDirectory()
        let storage = AppStorage(userDefaults: defaults, baseDirectoryURL: directory)

        var settings = AppSettings.default
        settings.hasAcceptedLegalTerms = true
        settings.streakCount = 12
        settings.lastKnotDateString = "2026-05-07"
        settings.lastMutationAtMs = 1_777_777_001
        settings.lastCloudSyncAtMs = 1_777_777_999
        settings.recentKnotsVisibleCount = 100
        settings.allKnotsCollapsedCount = -1
        settings.echoSentenceLimit = 99
        let state = TestFixtures.state(vocab: [], settings: settings)

        await storage.saveAppState(state, sequence: 1)
        let loaded = await storage.loadAppState()

        XCTAssertTrue(loaded.settings.hasAcceptedLegalTerms)
        XCTAssertEqual(loaded.settings.streakCount, 12)
        XCTAssertEqual(loaded.settings.lastKnotDateString, "2026-05-07")
        XCTAssertEqual(loaded.settings.lastMutationAtMs, 1_777_777_001)
        XCTAssertEqual(loaded.settings.lastCloudSyncAtMs, 1_777_777_999)
        XCTAssertEqual(loaded.settings.recentKnotsVisibleCount, 5)
        XCTAssertEqual(loaded.settings.allKnotsCollapsedCount, 5)
        XCTAssertEqual(loaded.settings.echoSentenceLimit, 10)
    }

    func testSaveWritesEncryptedPayloadAndRemovesLegacyDefaults() async throws {
        let defaults = isolatedUserDefaults()
        let directory = try makeTempDirectory()
        let storage = AppStorage(
            userDefaults: defaults,
            baseDirectoryURL: directory,
            cryptor: PrefixCryptor()
        )

        let state = TestFixtures.state(vocab: [TestFixtures.word(word: "secret-word", createdAt: 200)])
        await storage.saveAppState(state, sequence: 1)

        let primaryURL = directory
            .appendingPathComponent(AppStorage.storageFolderName, isDirectory: true)
            .appendingPathComponent(AppStorage.primaryFileName)
        let diskData = try Data(contentsOf: primaryURL)
        let diskText = String(data: diskData, encoding: .utf8) ?? ""
        XCTAssertTrue(diskText.hasPrefix("enc:"))
        XCTAssertFalse(diskText.contains("secret-word"))

        let defaultsData = try XCTUnwrap(defaults.data(forKey: AppStorage.defaultsKey))
        let defaultsText = String(data: defaultsData, encoding: .utf8) ?? ""
        XCTAssertTrue(defaultsText.hasPrefix("enc:"))
        XCTAssertFalse(defaultsText.contains("secret-word"))
        XCTAssertNil(defaults.data(forKey: AppStorage.legacyDefaultsKey))
    }

    func testLoadMigratesPlaintextStateWhenCryptorEnabled() async throws {
        let defaults = isolatedUserDefaults()
        let directory = try makeTempDirectory()
        let cryptor = PrefixCryptor()
        let storage = AppStorage(
            userDefaults: defaults,
            baseDirectoryURL: directory,
            cryptor: cryptor
        )

        let state = TestFixtures.state(vocab: [TestFixtures.word(word: "legacy-word", createdAt: 100)])
        let envelope = Envelope(schemaVersion: 2, savedAtMs: 1234, state: state)
        defaults.set(try JSONEncoder().encode(envelope), forKey: AppStorage.defaultsKey)

        let loaded = await storage.loadAppState()
        XCTAssertEqual(loaded, state)
    }

    func testLoadLegacySettingsWithoutDisplayAndThemeDefaultsCorrectly() async throws {
        let defaults = isolatedUserDefaults()
        let directory = try makeTempDirectory()
        let storage = AppStorage(userDefaults: defaults, baseDirectoryURL: directory)

        let legacyPayload = """
        {
          "schemaVersion": 2,
          "savedAtMs": 1739999999000,
          "state": {
            "vocab": [],
            "settings": {
              "targetLanguage": "Dutch",
              "aiQuotaExceeded": false,
              "showRecentPreview": true,
              "onboardingSeen": false,
              "showStoryCard": true,
              "reliabilityNotesSeen": false,
              "appLanguage": "system"
            },
            "recentEchos": [],
            "favoriteEchos": []
          }
        }
        """

        defaults.set(Data(legacyPayload.utf8), forKey: AppStorage.defaultsKey)
        let loaded = await storage.loadAppState()

        XCTAssertEqual(loaded.settings.fontScale, .standard)
        XCTAssertEqual(loaded.settings.proficiencyLevel, .beginnerA2)
        XCTAssertEqual(loaded.settings.themeMode, .system)
        XCTAssertEqual(loaded.settings.recentKnotsVisibleCount, 1)
        XCTAssertEqual(loaded.settings.allKnotsCollapsedCount, 5)
        XCTAssertEqual(loaded.settings.echoSentenceLimit, 5)
    }
}
