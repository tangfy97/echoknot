import Foundation
import Observation

/// Cloud storage for one account's records.
protocol SyncRemote: Sendable {
    /// Records changed after `since` (all when nil), and the newest server time among them.
    func pullKnots(userID: String, since: Date?) async throws -> (records: [Knot], latest: Date?)
    func pullEchoes(userID: String, since: Date?) async throws -> (records: [Echo], latest: Date?)
    func pullPreferences(userID: String) async throws -> Preferences?
    func push(userID: String, records: LibraryDatabase.DirtyRecords) async throws
    /// Whether the account has any records in the per-record collections yet.
    func hasRecords(userID: String) async throws -> Bool
    /// The 1.x one-document backup, if the account has one.
    func legacyBackup(userID: String) async throws -> PersistedState?
    /// Deletes everything stored for the account.
    func deleteAll(userID: String) async throws
}

/// Keeps the local library and the account's cloud records in step: pull, then push.
@MainActor
@Observable
final class SyncEngine {
    enum Status: Equatable {
        case off
        case syncing
        case upToDate(Date)
        case failed(String)
    }

    private(set) var status: Status = .off

    @ObservationIgnored private let store: LibraryStore
    @ObservationIgnored private let remote: SyncRemote
    /// The account to sync, or nil when sync is not allowed (no Premium or no Apple account).
    @ObservationIgnored var userID: () -> String? = { nil }
    @ObservationIgnored private var isRunning = false
    @ObservationIgnored private var runAgain = false
    @ObservationIgnored private var debounceTask: Task<Void, Never>?
    @ObservationIgnored private let debounce: Duration

    /// Overlap between pulls, so writes committed out of order are not missed.
    static let pullOverlap: TimeInterval = 60

    enum MetaKey {
        static let syncedUser = "sync.userID"
        static let lastKnotPull = "sync.lastKnotPull"
        static let lastEchoPull = "sync.lastEchoPull"
        static func legacyChecked(_ userID: String) -> String { "sync.legacyChecked.\(userID)" }
    }

    init(store: LibraryStore, remote: SyncRemote, debounce: Duration = .seconds(3)) {
        self.store = store
        self.remote = remote
        self.debounce = debounce
    }

    /// Syncs a few seconds after the last local change.
    func scheduleSync() {
        guard userID() != nil else { return }
        debounceTask?.cancel()
        debounceTask = Task { [weak self, debounce] in
            try? await Task.sleep(for: debounce)
            guard !Task.isCancelled else { return }
            await self?.syncNow()
        }
    }

    func syncNow() async {
        guard let userID = userID() else {
            status = .off
            return
        }
        guard !isRunning else {
            runAgain = true
            return
        }
        isRunning = true
        status = .syncing
        defer { isRunning = false }

        do {
            repeat {
                runAgain = false
                try await sync(userID: userID)
            } while runAgain
            status = .upToDate(.now)
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    private func sync(userID: String) async throws {
        let database = store.database

        // A different account (or the first sync): pull everything, upload everything.
        if try database.meta(MetaKey.syncedUser) != userID {
            try database.setMeta(MetaKey.lastKnotPull, nil)
            try database.setMeta(MetaKey.lastEchoPull, nil)
            try database.markAllDirty()
            try database.setMeta(MetaKey.syncedUser, userID)
        }

        // An account that only has a 1.x backup: bring it in once.
        if try database.meta(MetaKey.legacyChecked(userID)) == nil {
            if try await !remote.hasRecords(userID: userID), let backup = try await remote.legacyBackup(userID: userID) {
                let converted = LegacyConverter.convert(backup)
                store.merge(knots: converted.knots, echoes: converted.echoes, preferences: nil, markDirty: true)
            }
            try database.setMeta(MetaKey.legacyChecked(userID), "1")
        }

        let knotSince = try database.meta(MetaKey.lastKnotPull).flatMap(Int64.init).map { Date(millis: $0).addingTimeInterval(-Self.pullOverlap) }
        let knots = try await remote.pullKnots(userID: userID, since: knotSince)
        let echoSince = try database.meta(MetaKey.lastEchoPull).flatMap(Int64.init).map { Date(millis: $0).addingTimeInterval(-Self.pullOverlap) }
        let echoes = try await remote.pullEchoes(userID: userID, since: echoSince)
        let preferences = try await remote.pullPreferences(userID: userID)

        store.merge(knots: knots.records, echoes: echoes.records, preferences: preferences)
        if let latest = knots.latest { try database.setMeta(MetaKey.lastKnotPull, String(latest.millis)) }
        if let latest = echoes.latest { try database.setMeta(MetaKey.lastEchoPull, String(latest.millis)) }

        let dirty = try database.dirtyRecords()
        guard !dirty.isEmpty else { return }
        try await remote.push(userID: userID, records: dirty)
        try database.markPushed(dirty)
    }

    /// Deletes the account's cloud records and forgets the sync position.
    func deleteCloudData(userID: String) async throws {
        try await remote.deleteAll(userID: userID)
        let database = store.database
        try database.setMeta(MetaKey.syncedUser, nil)
        try database.setMeta(MetaKey.lastKnotPull, nil)
        try database.setMeta(MetaKey.lastEchoPull, nil)
        try database.setMeta(MetaKey.legacyChecked(userID), nil)
        status = .off
    }

    func stop() {
        debounceTask?.cancel()
        status = .off
    }
}
