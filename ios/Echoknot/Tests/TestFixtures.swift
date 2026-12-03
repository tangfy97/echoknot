import Foundation
@testable import Echoknot

enum TestFixtures {
    static func word(
        id: String = UUID().uuidString,
        word: String,
        translation: String = "translation",
        sample: String? = nil,
        sampleTranslation: String? = nil,
        context: String? = nil,
        language: String = "Dutch",
        createdAt: Int64,
        tags: [String] = [],
        grammar: WordGrammarInfo? = nil
    ) -> WordEntry {
        WordEntry(
            id: id,
            word: word,
            translation: translation,
            sampleUsage: sample,
            sampleUsageTranslation: sampleTranslation,
            context: context,
            language: language,
            createdAt: createdAt,
            tags: tags,
            grammar: grammar,
            aiExpansion: nil
        )
    }

    static func state(
        vocab: [WordEntry],
        settings: AppSettings = .default,
        recentEchos: [EchoStory] = [],
        favoriteEchos: [EchoStory] = []
    ) -> PersistedState {
        PersistedState(
            vocab: vocab,
            settings: settings,
            recentEchos: recentEchos,
            favoriteEchos: favoriteEchos
        )
    }
}

func isolatedUserDefaults() -> UserDefaults {
    let suiteName = "echoknot.tests.\(UUID().uuidString)"
    guard let defaults = UserDefaults(suiteName: suiteName) else {
        fatalError("Failed to create isolated UserDefaults suite")
    }
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
}

func withTemporaryDirectory(_ body: (URL) throws -> Void) throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("echoknot-tests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: url) }
    try body(url)
}

extension AIGateway {
    /// Never touches the network; every call fails as if offline.
    static let offlineStub = AIGateway(
        enrich: { _, _, _, _, _ in throw AIRequestError.offline },
        generateEcho: { _, _, _, _, _ in throw AIRequestError.offline },
        practice: { _, _, _, _ in throw AIRequestError.offline },
        check: { _, _, _, _, _ in throw AIRequestError.offline },
        fetchQuota: { throw AIRequestError.offline }
    )
}

// MARK: 2.x fixtures

@MainActor
func makeLibrary(now: @escaping () -> Date = { .now }) -> LibraryStore {
    LibraryStore(database: try! LibraryDatabase(url: nil), now: now)
}

/// A clock that moves forward one second each time it is read.
final class SteppingClock: @unchecked Sendable {
    private var current: Date
    init(start: Date = Date(timeIntervalSince1970: 1_800_000_000)) { current = start }
    func next() -> Date {
        current = current.addingTimeInterval(1)
        return current
    }
}

/// The cloud in memory. Each push gets a later server time, like Firestore's serverTimestamp.
actor FakeRemote: SyncRemote {
    private(set) var knots: [String: (Knot, Date)] = [:]
    private(set) var echoes: [String: (Echo, Date)] = [:]
    private(set) var preferences: Preferences?
    private(set) var pushCount = 0
    var legacy: LegacyBackup?
    private var serverTime = Date(timeIntervalSince1970: 1_900_000_000)
    /// Runs inside push, before records are stored: lets a test change the library mid-sync.
    var duringPush: (@Sendable () async -> Void)?

    func setLegacy(_ state: PersistedState?, updatedAtMs: Int64 = 1) {
        legacy = state.map { LegacyBackup(state: $0, updatedAtMs: updatedAtMs) }
    }
    func setDuringPush(_ action: (@Sendable () async -> Void)?) { duringPush = action }

    /// Stores a record as if another device had pushed it.
    func storeFromOtherDevice(_ knot: Knot) {
        serverTime = serverTime.addingTimeInterval(1)
        knots[knot.id] = (knot, serverTime)
    }

    func pullKnots(userID: String, since: Date?) async throws -> (records: [Knot], latest: Date?) {
        let matching = knots.values.filter { since == nil || $0.1 > since! }
        return (matching.map(\.0), matching.map(\.1).max())
    }

    func pullEchoes(userID: String, since: Date?) async throws -> (records: [Echo], latest: Date?) {
        let matching = echoes.values.filter { since == nil || $0.1 > since! }
        return (matching.map(\.0), matching.map(\.1).max())
    }

    func pullPreferences(userID: String) async throws -> Preferences? { preferences }

    func push(userID: String, records: LibraryDatabase.DirtyRecords) async throws {
        pushCount += 1
        if let duringPush { await duringPush() }
        serverTime = serverTime.addingTimeInterval(1)
        for knot in records.knots { knots[knot.id] = (knot, serverTime) }
        for echo in records.echoes { echoes[echo.id] = (echo, serverTime) }
        if let preferences = records.preferences { self.preferences = preferences }
    }

    func legacyBackup(userID: String) async throws -> LegacyBackup? { legacy }

    func deleteAll(userID: String) async throws {
        knots = [:]
        echoes = [:]
        preferences = nil
        legacy = nil
    }
}
