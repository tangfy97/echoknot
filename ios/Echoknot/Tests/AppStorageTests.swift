import XCTest
@testable import Echoknot

final class AppStorageTests: XCTestCase {
    private struct Envelope: Codable {
        let schemaVersion: Int
        let savedAtMs: Int64
        let state: PersistedState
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
}
