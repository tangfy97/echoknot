import Foundation
import GRDB

/// SQLite storage for the library. Each row keeps the record as JSON plus the columns sync
/// needs: `updatedAt` to compare versions and `dirty` for changes not yet uploaded.
final class LibraryDatabase: @unchecked Sendable {
    private let queue: DatabaseQueue
    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        return encoder
    }()
    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        return decoder
    }()

    /// `nil` keeps the database in memory (tests and previews).
    init(url: URL?) throws {
        if let url {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            var configuration = Configuration()
            configuration.prepareDatabase { db in
                try db.execute(sql: "PRAGMA journal_mode = WAL")
            }
            queue = try DatabaseQueue(path: url.path, configuration: configuration)
            try? FileManager.default.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: url.path
            )
        } else {
            queue = try DatabaseQueue()
        }
        try Self.migrator.migrate(queue)
    }

    static var defaultURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("echoknot", isDirectory: true).appendingPathComponent("library.sqlite")
    }

    private static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            for table in ["knot", "echo"] {
                try db.create(table: table) { t in
                    t.primaryKey("id", .text)
                    t.column("payload", .blob).notNull()
                    t.column("updatedAt", .integer).notNull()
                    t.column("dirty", .boolean).notNull().defaults(to: false)
                }
            }
            try db.create(table: "preferences") { t in
                t.primaryKey("id", .integer)
                t.column("payload", .blob).notNull()
                t.column("updatedAt", .integer).notNull()
                t.column("dirty", .boolean).notNull().defaults(to: false)
            }
            try db.create(table: "meta") { t in
                t.primaryKey("key", .text)
                t.column("value", .text).notNull()
            }
        }
        return migrator
    }

    // MARK: Records

    struct Snapshot {
        var knots: [Knot]
        var echoes: [Echo]
        var preferences: Preferences?
    }

    /// Everything, tombstones included.
    func load() throws -> Snapshot {
        try queue.read { db in
            let knots = try Row.fetchAll(db, sql: "SELECT payload FROM knot").compactMap { row -> Knot? in
                try? decoder.decode(Knot.self, from: row["payload"] as Data)
            }
            let echoes = try Row.fetchAll(db, sql: "SELECT payload FROM echo").compactMap { row -> Echo? in
                try? decoder.decode(Echo.self, from: row["payload"] as Data)
            }
            let preferences = try Row.fetchOne(db, sql: "SELECT payload FROM preferences WHERE id = 1")
                .flatMap { try? decoder.decode(Preferences.self, from: $0["payload"] as Data) }
            return Snapshot(knots: knots, echoes: echoes, preferences: preferences)
        }
    }

    func save(knots: [Knot], dirty: Bool) throws {
        guard !knots.isEmpty else { return }
        try queue.write { db in
            for knot in knots {
                try upsert(db, table: "knot", id: knot.id, payload: encoder.encode(knot), updatedAt: knot.updatedAt, dirty: dirty)
            }
        }
    }

    func save(echoes: [Echo], dirty: Bool) throws {
        guard !echoes.isEmpty else { return }
        try queue.write { db in
            for echo in echoes {
                try upsert(db, table: "echo", id: echo.id, payload: encoder.encode(echo), updatedAt: echo.updatedAt, dirty: dirty)
            }
        }
    }

    func save(preferences: Preferences, dirty: Bool) throws {
        try queue.write { db in
            try db.execute(
                sql: """
                INSERT INTO preferences (id, payload, updatedAt, dirty) VALUES (1, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET payload = excluded.payload, updatedAt = excluded.updatedAt, dirty = excluded.dirty
                """,
                arguments: [encoder.encode(preferences), preferences.updatedAt.millis, dirty]
            )
        }
    }

    private func upsert(_ db: GRDB.Database, table: String, id: String, payload: Data, updatedAt: Date, dirty: Bool) throws {
        try db.execute(
            sql: """
            INSERT INTO \(table) (id, payload, updatedAt, dirty) VALUES (?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET payload = excluded.payload, updatedAt = excluded.updatedAt, dirty = excluded.dirty
            """,
            arguments: [id, payload, updatedAt.millis, dirty]
        )
    }

    // MARK: Sync bookkeeping

    struct DirtyRecords {
        var knots: [Knot]
        var echoes: [Echo]
        var preferences: Preferences?

        var isEmpty: Bool { knots.isEmpty && echoes.isEmpty && preferences == nil }
    }

    func dirtyRecords() throws -> DirtyRecords {
        try queue.read { db in
            let knots = try Row.fetchAll(db, sql: "SELECT payload FROM knot WHERE dirty").compactMap {
                try? decoder.decode(Knot.self, from: $0["payload"] as Data)
            }
            let echoes = try Row.fetchAll(db, sql: "SELECT payload FROM echo WHERE dirty").compactMap {
                try? decoder.decode(Echo.self, from: $0["payload"] as Data)
            }
            let preferences = try Row.fetchOne(db, sql: "SELECT payload FROM preferences WHERE id = 1 AND dirty")
                .flatMap { try? decoder.decode(Preferences.self, from: $0["payload"] as Data) }
            return DirtyRecords(knots: knots, echoes: echoes, preferences: preferences)
        }
    }

    /// Clears `dirty` only on rows still at the version that was uploaded, so edits made
    /// while the upload ran stay queued.
    func markPushed(_ pushed: DirtyRecords) throws {
        try queue.write { db in
            for knot in pushed.knots {
                try db.execute(
                    sql: "UPDATE knot SET dirty = 0 WHERE id = ? AND updatedAt = ?",
                    arguments: [knot.id, knot.updatedAt.millis]
                )
            }
            for echo in pushed.echoes {
                try db.execute(
                    sql: "UPDATE echo SET dirty = 0 WHERE id = ? AND updatedAt = ?",
                    arguments: [echo.id, echo.updatedAt.millis]
                )
            }
            if let preferences = pushed.preferences {
                try db.execute(
                    sql: "UPDATE preferences SET dirty = 0 WHERE id = 1 AND updatedAt = ?",
                    arguments: [preferences.updatedAt.millis]
                )
            }
        }
    }

    /// Marks every row for upload, e.g. after signing in to a new account.
    func markAllDirty() throws {
        try queue.write { db in
            try db.execute(sql: "UPDATE knot SET dirty = 1")
            try db.execute(sql: "UPDATE echo SET dirty = 1")
            try db.execute(sql: "UPDATE preferences SET dirty = 1")
        }
    }

    // MARK: Meta

    func meta(_ key: String) throws -> String? {
        try queue.read { db in
            try String.fetchOne(db, sql: "SELECT value FROM meta WHERE key = ?", arguments: [key])
        }
    }

    func setMeta(_ key: String, _ value: String?) throws {
        try queue.write { db in
            if let value {
                try db.execute(
                    sql: "INSERT INTO meta (key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                    arguments: [key, value]
                )
            } else {
                try db.execute(sql: "DELETE FROM meta WHERE key = ?", arguments: [key])
            }
        }
    }

    /// Removes every record and all sync bookkeeping.
    func eraseAll() throws {
        try queue.write { db in
            try db.execute(sql: "DELETE FROM knot")
            try db.execute(sql: "DELETE FROM echo")
            try db.execute(sql: "DELETE FROM preferences")
            try db.execute(sql: "DELETE FROM meta")
        }
    }
}

extension Date {
    /// Whole milliseconds since 1970: how record versions are compared and synced.
    var millis: Int64 { Int64((timeIntervalSince1970 * 1000).rounded()) }

    init(millis: Int64) {
        self.init(timeIntervalSince1970: TimeInterval(millis) / 1000)
    }

    /// This date cut to whole milliseconds, so it survives storage and sync unchanged.
    var truncatedToMillis: Date { Date(millis: millis) }
}
