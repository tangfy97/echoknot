import XCTest
@testable import Echoknot

@MainActor
final class SyncEngineTests: XCTestCase {
    private func engine(_ library: LibraryStore, _ remote: FakeRemote, user: String? = "user-1") -> SyncEngine {
        let sync = SyncEngine(store: library, remote: remote, debounce: .milliseconds(10))
        sync.userID = { user }
        return sync
    }

    func testFirstSyncUploadsTheWholeLibrary() async throws {
        let library = makeLibrary(now: SteppingClock().next)
        library.addKnot(Knot(word: "fiets", language: .dutch))
        library.addKnot(Knot(word: "regen", language: .dutch))
        library.merge(knots: [Knot(id: "seen-before", word: "hej", language: .swedish)], echoes: [], preferences: nil)
        let remote = FakeRemote()

        await engine(library, remote).syncNow()

        let stored = await remote.knots.count
        XCTAssertEqual(stored, 3, "a new account gets everything, including clean rows")
        XCTAssertTrue(try library.database.dirtyRecords().isEmpty)
    }

    func testPullBringsInOtherDevicesChanges() async throws {
        let library = makeLibrary(now: SteppingClock().next)
        let remote = FakeRemote()
        let sync = engine(library, remote)
        await sync.syncNow()

        await remote.storeFromOtherDevice(Knot(id: "k2", word: "lagom", language: .swedish, translation: "just right"))
        await sync.syncNow()

        XCTAssertEqual(library.knot(id: "k2")?.translation, "just right")
        XCTAssertEqual(sync.status.isUpToDate, true)
    }

    func testOlderRemoteVersionDoesNotOverwriteALocalEdit() async throws {
        let clock = SteppingClock()
        let library = makeLibrary(now: clock.next)
        let remote = FakeRemote()
        let sync = engine(library, remote)
        let knot = library.addKnot(Knot(word: "fiets", language: .dutch, translation: "v1"))
        await sync.syncNow()

        // Another device edited earlier than this one, but uploads later.
        var stale = knot
        stale.translation = "stale"
        stale.updatedAt = knot.updatedAt.addingTimeInterval(0.5)
        var edited = knot
        edited.translation = "mine"
        library.updateKnot(edited)
        await remote.storeFromOtherDevice(stale)

        await sync.syncNow()

        XCTAssertEqual(library.knot(id: knot.id)?.translation, "mine")
        let cloud = await remote.knots[knot.id]?.0.translation
        XCTAssertEqual(cloud, "mine")
    }

    func testEditDuringSyncIsUploadedNextTime() async throws {
        let library = makeLibrary(now: SteppingClock().next)
        let remote = FakeRemote()
        let sync = engine(library, remote)
        let knot = library.addKnot(Knot(word: "fiets", language: .dutch))
        await remote.setDuringPush { @MainActor in
            var edited = knot
            edited.translation = "typed during sync"
            library.updateKnot(edited)
        }

        await sync.syncNow()
        await remote.setDuringPush(nil)
        XCTAssertEqual(try library.database.dirtyRecords().knots.map(\.translation), ["typed during sync"])

        await sync.syncNow()
        let cloud = await remote.knots[knot.id]?.0.translation
        XCTAssertEqual(cloud, "typed during sync")
        XCTAssertEqual(library.knot(id: knot.id)?.translation, "typed during sync")
    }

    func testOneTimeImportOfTheOldBackup() async throws {
        let library = makeLibrary(now: SteppingClock().next)
        let remote = FakeRemote()
        await remote.setLegacy(TestFixtures.state(vocab: [
            TestFixtures.word(id: "old-1", word: "gezellig", translation: "cozy", createdAt: 1_700_000_000_000),
        ]))

        await engine(library, remote).syncNow()

        XCTAssertEqual(library.knot(id: "old-1")?.translation, "cozy")
        let uploaded = await remote.knots["old-1"] != nil
        XCTAssertTrue(uploaded, "imported knots move to the new collections")
    }

    func testOldAppVersionOnAnotherDeviceKeepsAddingWords() async throws {
        let library = makeLibrary(now: SteppingClock().next)
        let remote = FakeRemote()
        let sync = engine(library, remote)
        await remote.setLegacy(TestFixtures.state(vocab: [
            TestFixtures.word(id: "a", word: "fiets", createdAt: 1_700_000_000_000),
        ]), updatedAtMs: 10)
        await sync.syncNow()
        library.deleteKnots(ids: ["a"])

        // 1.x on another phone adds a word and rewrites its backup (still holding "a").
        await remote.setLegacy(TestFixtures.state(vocab: [
            TestFixtures.word(id: "a", word: "fiets", createdAt: 1_700_000_000_000),
            TestFixtures.word(id: "b", word: "regen", createdAt: 1_700_000_100_000),
        ]), updatedAtMs: 20)
        await sync.syncNow()

        XCTAssertNotNil(library.knot(id: "b"), "the new 1.x word arrives")
        XCTAssertNil(library.knot(id: "a"), "a word deleted here stays deleted")
    }

    func testFailureShowsAPlainMessage() {
        XCTAssertEqual(SyncEngine.message(for: URLError(.notConnectedToInternet)), "You're offline. Backup resumes when you're connected.")
        XCTAssertEqual(SyncEngine.message(for: NSError(domain: "FIRFirestoreErrorDomain", code: 7)), "Backup didn't finish. Echoknot will try again shortly.")
    }

    func testNoSyncWithoutAnAccount() async {
        let library = makeLibrary()
        library.addKnot(Knot(word: "fiets", language: .dutch))
        let remote = FakeRemote()

        let sync = engine(library, remote, user: nil)
        await sync.syncNow()

        let pushes = await remote.pushCount
        XCTAssertEqual(pushes, 0)
        XCTAssertEqual(sync.status, .off)
    }

    func testDeletingCloudDataStartsFreshNextTime() async throws {
        let library = makeLibrary(now: SteppingClock().next)
        library.addKnot(Knot(word: "fiets", language: .dutch))
        let remote = FakeRemote()
        let sync = engine(library, remote)
        await sync.syncNow()

        try await sync.deleteCloudData(userID: "user-1")

        let remaining = await remote.knots.count
        XCTAssertEqual(remaining, 0)
        XCTAssertEqual(library.knots.count, 1, "knots on the device stay")
        XCTAssertNil(try library.database.meta(SyncEngine.MetaKey.syncedUser))
    }
}

private extension SyncEngine.Status {
    var isUpToDate: Bool {
        if case .upToDate = self { return true }
        return false
    }
}
