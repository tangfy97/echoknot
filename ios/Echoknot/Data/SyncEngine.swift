import Foundation
import Observation

/// Cloud storage for one account's records.
protocol SyncRemote: Sendable {
    /// Records changed after `since` (all when nil), and the newest server time among them.
    func pullKnots(userID: String, since: Date?) async throws -> (records: [Knot], latest: Date?)
    func pullEchoes(userID: String, since: Date?) async throws -> (records: [Echo], latest: Date?)
    func pullPreferences(userID: String) async throws -> Preferences?
    func push(userID: String, records: LibraryDatabase.DirtyRecords) async throws
    /// The 1.x one-document backup and when 1.x last wrote it, if the account has one.
    /// App 1.3 and earlier keep writing it, so it can change after 2.x has imported it.
    func legacyBackup(userID: String) async throws -> LegacyBackup?
    /// Deletes everything stored for the account.
    func deleteAll(userID: String) async throws
}

struct LegacyBackup: Sendable {
    var state: PersistedState
    var updatedAtMs: Int64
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
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    @ObservationIgnored private var failures = 0
    /// Waits before retrying after a failed sync: 10 s, 30 s, 2 min, then every 10 min.
    static let retryDelays: [Duration] = [.seconds(10), .seconds(30), .seconds(120), .seconds(600)]

    /// Overlap between pulls, so writes committed out of order are not missed.
    static let pullOverlap: TimeInterval = 60

    enum MetaKey {
        static let syncedUser = "sync.userID"
        static let lastKnotPull = "sync.lastKnotPull"
        static let lastEchoPull = "sync.lastEchoPull"
        static func legacyImported(_ userID: String) -> String { "sync.legacyImported.\(userID)" }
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
            failures = 0
            retryTask?.cancel()
            status = .upToDate(.now)
        } catch {
            status = .failed(Self.message(for: error))
            scheduleRetry()
        }
    }

    private func scheduleRetry() {
        let delay = Self.retryDelays[min(failures, Self.retryDelays.count - 1)]
        failures += 1
        retryTask?.cancel()
        retryTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            await self?.syncNow()
        }
    }

    /// What the learner sees when a backup fails. The details are Firebase's, not theirs.
    static func message(for error: Error) -> String {
        let nsError = error as NSError
        let offlineCodes = [NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost, NSURLErrorDataNotAllowed]
        // Firestore reports no connection as UNAVAILABLE (14).
        if (nsError.domain == NSURLErrorDomain && offlineCodes.contains(nsError.code))
            || (nsError.domain == "FIRFirestoreErrorDomain" && nsError.code == 14) {
            return String(localized: "You're offline. Backup resumes when you're connected.")
        }
        return String(localized: "Backup didn't finish. Echoknot will try again shortly.")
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

        // The 1.x backup, whenever 1.x has written it since the last import. Its records carry
        // their creation time as their version, so they only add knots this library doesn't
        // have; edits and deletions made here always win.
        if let backup = try await remote.legacyBackup(userID: userID) {
            let imported = try database.meta(MetaKey.legacyImported(userID)).flatMap(Int64.init) ?? 0
            if backup.updatedAtMs > imported {
                let converted = LegacyConverter.convert(backup.state)
                store.merge(knots: converted.knots, echoes: converted.echoes, preferences: nil, markDirty: true)
                try database.setMeta(MetaKey.legacyImported(userID), String(backup.updatedAtMs))
            }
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
        try database.setMeta(MetaKey.legacyImported(userID), nil)
        status = .off
    }

    func stop() {
        debounceTask?.cancel()
        retryTask?.cancel()
        failures = 0
        status = .off
    }
}
