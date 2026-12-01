import FirebaseFirestore
import Foundation

private func firestoreSyncCurrentTimeMs() -> Int64 {
    Int64(Date().timeIntervalSince1970 * 1000)
}

protocol AppCloudSyncing: Sendable {
    func synchronize(profile: AppAccountProfile, localState: PersistedState) async throws -> PersistedState
    func upload(profile: AppAccountProfile, state: PersistedState) async throws -> PersistedState
    /// Removes the user's backup and profile documents.
    func deleteCloudData(userID: String) async throws
}

enum FirestoreSyncServiceError: LocalizedError {
    case invalidRemotePayload

    var errorDescription: String? {
        switch self {
        case .invalidRemotePayload:
            return "Cloud backup data could not be read."
        }
    }
}

actor FirestoreSyncService: AppCloudSyncing {
    static let shared = FirestoreSyncService()

    private enum Field {
        static let schemaVersion = "schemaVersion"
        static let updatedAtMs = "updatedAtMs"
        static let state = "state"
        static let createdAtMs = "createdAtMs"
        static let email = "email"
        static let displayName = "displayName"
        static let lastSignedInAtMs = "lastSignedInAtMs"
    }

    private let db = Firestore.firestore()
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let schemaVersion = 1

    func synchronize(profile: AppAccountProfile, localState: PersistedState) async throws -> PersistedState {
        let localCandidate = localState.normalizedForCloudSync()
        try await upsertProfile(profile)

        let snapshot = try await stateDocument(for: profile.userID).getDocument()
        guard snapshot.exists else {
            guard localCandidate.hasMeaningfulCloudContent else {
                return localCandidate
            }
            return try await upload(profile: profile, state: localCandidate)
        }

        let remote = try decodeRemoteState(from: snapshot)

        // A device that has never synced (fresh install, reinstall, after a reset) must not
        // replace the backup. With nothing of its own it restores; otherwise both sides merge.
        if localCandidate.settings.lastCloudSyncAtMs == 0 {
            guard localCandidate.hasUserContent else {
                return remote
            }
            return try await upload(profile: profile, state: localCandidate.mergedForFirstSync(with: remote))
        }

        let localMutation = localCandidate.effectiveMutationAtMs
        let remoteUpdatedAtMs = remote.settings.lastCloudSyncAtMs

        if localCandidate.shouldPreferLocalState(overRemoteUpdatedAtMs: remoteUpdatedAtMs) {
            return try await upload(profile: profile, state: localCandidate)
        }

        if !localCandidate.hasMeaningfulCloudContent {
            return remote
        }

        if remoteUpdatedAtMs >= localMutation {
            return remote
        }

        return try await upload(profile: profile, state: localCandidate)
    }

    func upload(profile: AppAccountProfile, state: PersistedState) async throws -> PersistedState {
        let updatedAtMs = max(state.effectiveMutationAtMs, Self.currentTimeMs())
        let syncedState = state.withCloudSyncTimestamp(updatedAtMs)
        let payload: [String: Any] = [
            Field.schemaVersion: schemaVersion,
            Field.updatedAtMs: updatedAtMs,
            Field.state: try encodeState(syncedState)
        ]
        try await upsertProfile(profile)
        try await stateDocument(for: profile.userID).setData(payload, merge: true)
        return syncedState
    }

    func deleteCloudData(userID: String) async throws {
        try await stateDocument(for: userID).delete()
        try await userDocument(for: userID).delete()
    }

    private func upsertProfile(_ profile: AppAccountProfile) async throws {
        let now = Self.currentTimeMs()
        var data: [String: Any] = [
            Field.lastSignedInAtMs: now,
            Field.createdAtMs: now
        ]
        if let email = profile.email {
            data[Field.email] = email
        }
        if let displayName = profile.displayName, !displayName.isEmpty {
            data[Field.displayName] = displayName
        }
        try await userDocument(for: profile.userID).setData(data, merge: true)
    }

    private func decodeRemoteState(from snapshot: DocumentSnapshot) throws -> PersistedState {
        guard let data = snapshot.data(),
              let statePayload = data[Field.state] as? [String: Any] else {
            throw FirestoreSyncServiceError.invalidRemotePayload
        }
        let updatedAtMs: Int64
        if let int64Value = data[Field.updatedAtMs] as? Int64 {
            updatedAtMs = int64Value
        } else if let intValue = data[Field.updatedAtMs] as? Int {
            updatedAtMs = Int64(intValue)
        } else if let numberValue = data[Field.updatedAtMs] as? NSNumber {
            updatedAtMs = numberValue.int64Value
        } else {
            updatedAtMs = Self.currentTimeMs()
        }
        let state = try decodeState(statePayload).withCloudSyncTimestamp(updatedAtMs)
        return state
    }

    private func encodeState(_ state: PersistedState) throws -> [String: Any] {
        let data = try encoder.encode(state)
        guard let object = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] else {
            throw FirestoreSyncServiceError.invalidRemotePayload
        }
        return object
    }

    private func decodeState(_ payload: [String: Any]) throws -> PersistedState {
        let data = try JSONSerialization.data(withJSONObject: payload, options: [])
        return try decoder.decode(PersistedState.self, from: data)
    }

    private func userDocument(for userID: String) -> DocumentReference {
        db.collection("users").document(userID)
    }

    private func stateDocument(for userID: String) -> DocumentReference {
        userDocument(for: userID)
            .collection("settings")
            .document("profile")
    }

    private static func currentTimeMs() -> Int64 {
        firestoreSyncCurrentTimeMs()
    }
}

extension PersistedState {
    /// Words or stories the user made, as opposed to preferences.
    var hasUserContent: Bool {
        !vocab.isEmpty || !recentEchos.isEmpty || !favoriteEchos.isEmpty
    }

    /// Union of both sides by id. This device's entries and preferences win on a clash.
    /// Echo lists keep the newest five, the most `firestore.rules` accepts.
    func mergedForFirstSync(with remote: PersistedState) -> PersistedState {
        func union<T: Identifiable>(_ local: [T], _ remote: [T]) -> [T] where T.ID == String {
            let localIDs = Set(local.map(\.id))
            return local + remote.filter { !localIDs.contains($0.id) }
        }
        func newestEchos(_ echos: [EchoStory]) -> [EchoStory] {
            Array(echos.sorted { $0.createdAt > $1.createdAt }.prefix(5))
        }

        var merged = self
        merged.vocab = union(vocab, remote.vocab).sorted { $0.createdAt > $1.createdAt }
        merged.recentEchos = newestEchos(union(recentEchos, remote.recentEchos))
        merged.favoriteEchos = newestEchos(union(favoriteEchos, remote.favoriteEchos))
        // The streak belongs to whichever side captured a knot most recently.
        if remote.settings.lastKnotDateString > settings.lastKnotDateString {
            merged.settings.lastKnotDateString = remote.settings.lastKnotDateString
            merged.settings.streakCount = remote.settings.streakCount
        }
        return merged
    }
}

private extension PersistedState {
    var hasMeaningfulCloudContent: Bool {
        let defaultSettings = AppSettings.default
        let settingsDiffer = settings.normalizedForContentComparison() != defaultSettings.normalizedForContentComparison()
        return !vocab.isEmpty
            || !recentEchos.isEmpty
            || !favoriteEchos.isEmpty
            || settingsDiffer
    }

    var effectiveMutationAtMs: Int64 {
        let trackedMutation = settings.lastMutationAtMs
        if trackedMutation > 0 {
            return trackedMutation
        }

        let contentTimestamps = vocab.map(\.createdAt)
            + recentEchos.map(\.createdAt)
            + favoriteEchos.map(\.createdAt)
        return contentTimestamps.max() ?? firestoreSyncCurrentTimeMs()
    }

    func normalizedForCloudSync() -> PersistedState {
        guard hasMeaningfulCloudContent else { return self }
        if settings.lastMutationAtMs > 0 {
            return self
        }

        var next = self
        next.settings.lastMutationAtMs = effectiveMutationAtMs
        return next
    }

    func withCloudSyncTimestamp(_ timestamp: Int64) -> PersistedState {
        var next = self
        next.settings.lastCloudSyncAtMs = timestamp
        if next.settings.lastMutationAtMs == 0 {
            next.settings.lastMutationAtMs = timestamp
        }
        return next
    }

    func shouldPreferLocalState(overRemoteUpdatedAtMs remoteUpdatedAtMs: Int64) -> Bool {
        guard hasMeaningfulCloudContent else { return false }
        let lastCloudSyncAtMs = settings.lastCloudSyncAtMs
        let localMutationAtMs = effectiveMutationAtMs

        if lastCloudSyncAtMs == 0 {
            return true
        }

        if localMutationAtMs > lastCloudSyncAtMs && localMutationAtMs >= remoteUpdatedAtMs {
            return true
        }

        return false
    }
}

private extension AppSettings {
    func normalizedForContentComparison() -> AppSettings {
        var copy = self
        copy.lastMutationAtMs = 0
        copy.lastCloudSyncAtMs = 0
        return copy
    }
}
