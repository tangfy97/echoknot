import FirebaseFirestore
import Foundation

/// `users/{uid}/knots/{id}`, `users/{uid}/echoes/{id}`, `users/{uid}/prefs/main`.
/// Each document holds the record's JSON fields (dates as milliseconds) plus
/// `serverUpdatedAt`, the server's write time, which incremental pulls query on.
struct FirestoreRemote: SyncRemote {
    private static let batchLimit = 400
    private static let serverTimeField = "serverUpdatedAt"
    private static let schemaField = "schema"
    private static let schemaVersion = 2

    private var db: Firestore { Firestore.firestore() }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        return decoder
    }()

    private func user(_ userID: String) -> DocumentReference { db.collection("users").document(userID) }
    private func knots(_ userID: String) -> CollectionReference { user(userID).collection("knots") }
    private func echoes(_ userID: String) -> CollectionReference { user(userID).collection("echoes") }
    private func preferences(_ userID: String) -> DocumentReference { user(userID).collection("prefs").document("main") }
    private func legacyDocument(_ userID: String) -> DocumentReference { user(userID).collection("settings").document("profile") }

    // MARK: Pull

    func pullKnots(userID: String, since: Date?) async throws -> (records: [Knot], latest: Date?) {
        try await pull(knots(userID), since: since, as: Knot.self)
    }

    func pullEchoes(userID: String, since: Date?) async throws -> (records: [Echo], latest: Date?) {
        try await pull(echoes(userID), since: since, as: Echo.self)
    }

    func pullPreferences(userID: String) async throws -> Preferences? {
        let snapshot = try await preferences(userID).getDocument(source: .server)
        guard let data = snapshot.data() else { return nil }
        return Self.decode(Preferences.self, from: data)
    }

    private func pull<Record: Decodable>(_ collection: CollectionReference, since: Date?, as type: Record.Type) async throws -> (records: [Record], latest: Date?) {
        let query: Query = since.map {
            collection.whereField(Self.serverTimeField, isGreaterThan: Timestamp(date: $0))
        } ?? collection
        let snapshot = try await query.getDocuments(source: .server)
        var latest: Date?
        let records = snapshot.documents.compactMap { document -> Record? in
            let data = document.data()
            if let time = (data[Self.serverTimeField] as? Timestamp)?.dateValue() {
                latest = max(latest ?? time, time)
            }
            return Self.decode(Record.self, from: data)
        }
        return (records, latest)
    }

    private static func decode<Record: Decodable>(_ type: Record.Type, from data: [String: Any]) -> Record? {
        var fields = data
        fields.removeValue(forKey: serverTimeField)
        fields.removeValue(forKey: schemaField)
        guard JSONSerialization.isValidJSONObject(fields),
              let json = try? JSONSerialization.data(withJSONObject: fields) else { return nil }
        return try? decoder.decode(Record.self, from: json)
    }

    // MARK: Push

    func push(userID: String, records: LibraryDatabase.DirtyRecords) async throws {
        var writes: [(DocumentReference, [String: Any])] = []
        for knot in records.knots {
            writes.append((knots(userID).document(knot.id), try Self.fields(knot)))
        }
        for echo in records.echoes {
            writes.append((echoes(userID).document(echo.id), try Self.fields(echo)))
        }
        if let preferences = records.preferences {
            writes.append((self.preferences(userID), try Self.fields(preferences)))
        }

        var start = 0
        while start < writes.count {
            let batch = db.batch()
            for (reference, fields) in writes[start..<min(start + Self.batchLimit, writes.count)] {
                batch.setData(fields, forDocument: reference)
            }
            try await batch.commit()
            start += Self.batchLimit
        }
    }

    private static func fields<Record: Encodable>(_ record: Record) throws -> [String: Any] {
        let json = try encoder.encode(record)
        guard var fields = try JSONSerialization.jsonObject(with: json) as? [String: Any] else { return [:] }
        fields[serverTimeField] = FieldValue.serverTimestamp()
        fields[schemaField] = schemaVersion
        return fields
    }

    // MARK: Account

    func legacyBackup(userID: String) async throws -> LegacyBackup? {
        let snapshot = try await legacyDocument(userID).getDocument(source: .server)
        guard let data = snapshot.data(),
              let state = data["state"] as? [String: Any],
              JSONSerialization.isValidJSONObject(state),
              let json = try? JSONSerialization.data(withJSONObject: state),
              let decoded = try? JSONDecoder().decode(PersistedState.self, from: json) else { return nil }
        let updatedAtMs = (data["updatedAtMs"] as? NSNumber)?.int64Value ?? decoded.settings.lastCloudSyncAtMs
        return LegacyBackup(state: decoded, updatedAtMs: updatedAtMs)
    }

    func deleteAll(userID: String) async throws {
        var references: [DocumentReference] = []
        for collection in [knots(userID), echoes(userID)] {
            references += try await collection.getDocuments(source: .server).documents.map(\.reference)
        }
        references += [preferences(userID), legacyDocument(userID), user(userID)]

        var start = 0
        while start < references.count {
            let batch = db.batch()
            for reference in references[start..<min(start + Self.batchLimit, references.count)] {
                batch.deleteDocument(reference)
            }
            try await batch.commit()
            start += Self.batchLimit
        }
    }
}
