import Foundation
import Observation

/// The learner's knots, stories and preferences. Views read the live arrays; every change
/// is written to SQLite at once and marked for sync.
@MainActor
@Observable
final class LibraryStore {
    /// Live knots, newest first. Deleted knots are not here.
    private(set) var knots: [Knot] = []
    /// Live stories, newest first.
    private(set) var echoes: [Echo] = []
    private(set) var preferences = Preferences()

    @ObservationIgnored let database: LibraryDatabase
    /// Called after every local change; the sync engine schedules an upload from it.
    @ObservationIgnored var onLocalChange: (() -> Void)?
    @ObservationIgnored private var now: () -> Date
    /// Every record by id, deleted ones included, for version checks.
    @ObservationIgnored private var knotsByID: [String: Knot] = [:]
    @ObservationIgnored private var echoesByID: [String: Echo] = [:]

    init(database: LibraryDatabase, now: @escaping () -> Date = { .now }) {
        self.database = database
        self.now = now
        reload()
    }

    func reload() {
        let snapshot = (try? database.load()) ?? .init(knots: [], echoes: [], preferences: nil)
        knotsByID = Dictionary(snapshot.knots.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
        echoesByID = Dictionary(snapshot.echoes.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
        preferences = snapshot.preferences ?? Preferences()
        publish()
    }

    private func publish() {
        knots = knotsByID.values.filter { !$0.isDeleted }.sorted { $0.createdAt > $1.createdAt }
        echoes = echoesByID.values.filter { !$0.isDeleted }.sorted { $0.createdAt > $1.createdAt }
    }

    private func stamp() -> Date { now().truncatedToMillis }

    func knot(id: String) -> Knot? {
        // The index isn't observed; reading `knots` here redraws an open page when its knot changes.
        access(keyPath: \.knots)
        return knotsByID[id].flatMap { $0.isDeleted ? nil : $0 }
    }

    /// The knot `word` already is, however it's cased and with or without its article ("Fiets",
    /// "de fiets"). Accents count: schon and schön, ano and año are different words.
    func knot(matching word: String, language: LearningLanguage) -> Knot? {
        let word = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty else { return nil }
        func isSame(_ other: String) -> Bool { other.compare(word, options: .caseInsensitive) == .orderedSame }
        return knots.first { $0.language == language && isSame($0.word) }
            ?? knots.first { $0.language == language && isSame($0.displayWord) }
    }

    // MARK: Knots

    @discardableResult
    func addKnot(_ draft: Knot) -> Knot {
        var knot = draft
        let time = stamp()
        knot.word = knot.word.trimmingCharacters(in: .whitespacesAndNewlines)
        knot.createdAt = time
        knot.updatedAt = time
        knot.deletedAt = nil
        writeKnots([knot])
        return knot
    }

    func updateKnot(_ knot: Knot) {
        guard let existing = knotsByID[knot.id], !existing.isDeleted else { return }
        var updated = knot
        updated.createdAt = existing.createdAt
        updated.updatedAt = stamp()
        writeKnots([updated])
    }

    func deleteKnots(ids: [String]) {
        let time = stamp()
        let deleted = ids.compactMap { knotsByID[$0] }.filter { !$0.isDeleted }.map { knot -> Knot in
            var knot = knot
            knot.deletedAt = time
            knot.updatedAt = time
            return knot
        }
        writeKnots(deleted)
    }

    private func writeKnots(_ changed: [Knot]) {
        guard !changed.isEmpty else { return }
        try? database.save(knots: changed, dirty: true)
        for knot in changed { knotsByID[knot.id] = knot }
        publish()
        onLocalChange?()
    }

    // MARK: Echoes

    @discardableResult
    func addEcho(_ draft: Echo) -> Echo {
        var echo = draft
        let time = stamp()
        echo.createdAt = time
        echo.updatedAt = time
        writeEchoes([echo])
        return echo
    }

    func setFavorite(_ isFavorite: Bool, echoID: String) {
        guard var echo = echoesByID[echoID], !echo.isDeleted, echo.isFavorite != isFavorite else { return }
        echo.isFavorite = isFavorite
        echo.updatedAt = stamp()
        writeEchoes([echo])
    }

    func deleteEchoes(ids: [String]) {
        let time = stamp()
        let deleted = ids.compactMap { echoesByID[$0] }.filter { !$0.isDeleted }.map { echo -> Echo in
            var echo = echo
            echo.deletedAt = time
            echo.updatedAt = time
            return echo
        }
        writeEchoes(deleted)
    }

    private func writeEchoes(_ changed: [Echo]) {
        guard !changed.isEmpty else { return }
        try? database.save(echoes: changed, dirty: true)
        for echo in changed { echoesByID[echo.id] = echo }
        publish()
        onLocalChange?()
    }

    // MARK: Preferences

    func updatePreferences(_ change: (inout Preferences) -> Void) {
        var next = preferences
        change(&next)
        guard next != preferences else { return }
        next.updatedAt = stamp()
        preferences = next
        try? database.save(preferences: next, dirty: true)
        onLocalChange?()
    }

    /// Deletes every knot and story (synced as deletions) and resets preferences.
    func deleteEverything() {
        deleteKnots(ids: Array(knotsByID.keys))
        deleteEchoes(ids: Array(echoesByID.keys))
        updatePreferences { $0 = Preferences() }
    }

    // MARK: Sync and import

    /// Applies records from the cloud or an import. A record replaces the local one only if
    /// it is newer; applied records are not marked for upload again.
    @discardableResult
    func merge(knots incoming: [Knot], echoes incomingEchoes: [Echo], preferences incomingPreferences: Preferences?, markDirty: Bool = false) -> Int {
        let newerKnots = incoming.filter { SyncMerge.shouldApply(incoming: $0.updatedAt, local: knotsByID[$0.id]?.updatedAt) }
        let newerEchoes = incomingEchoes.filter { SyncMerge.shouldApply(incoming: $0.updatedAt, local: echoesByID[$0.id]?.updatedAt) }
        try? database.save(knots: newerKnots, dirty: markDirty)
        try? database.save(echoes: newerEchoes, dirty: markDirty)
        for knot in newerKnots { knotsByID[knot.id] = knot }
        for echo in newerEchoes { echoesByID[echo.id] = echo }

        var appliedPreferences = false
        if let incomingPreferences, SyncMerge.shouldApply(incoming: incomingPreferences.updatedAt, local: preferences.updatedAt) {
            preferences = incomingPreferences
            try? database.save(preferences: incomingPreferences, dirty: markDirty)
            appliedPreferences = true
        }
        if !newerKnots.isEmpty || !newerEchoes.isEmpty { publish() }
        if markDirty, !(newerKnots.isEmpty && newerEchoes.isEmpty && !appliedPreferences) { onLocalChange?() }
        return newerKnots.count + newerEchoes.count + (appliedPreferences ? 1 : 0)
    }
}

enum SyncMerge {
    /// Last writer wins, per record.
    static func shouldApply(incoming: Date, local: Date?) -> Bool {
        guard let local else { return true }
        return incoming.millis > local.millis
    }
}
