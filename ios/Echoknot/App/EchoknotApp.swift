import FirebaseAppCheck
import FirebaseCore
import SwiftUI

/// App Attest on devices; the debug provider in Debug builds and on the simulator, which
/// cannot attest. A debug build prints its token to the console once; register it in
/// Firebase console > App Check > Manage debug tokens.
final class EchoknotAppCheckProviderFactory: NSObject, AppCheckProviderFactory {
    func createProvider(with app: FirebaseApp) -> AppCheckProvider? {
        #if DEBUG || targetEnvironment(simulator)
        return AppCheckDebugProvider(app: app)
        #else
        return AppAttestProvider(app: app)
        #endif
    }
}

enum FirebaseBootstrap {
    /// Must run before anything touches Firebase.
    static func configureIfNeeded() {
        guard FirebaseApp.app() == nil else { return }
        AppCheck.setAppCheckProviderFactory(EchoknotAppCheckProviderFactory())
        FirebaseApp.configure()
    }
}

/// Builds the app's models once and wires them together.
@MainActor
final class AppEnvironment {
    let library: LibraryStore
    let ai: AIModel
    let sync: SyncEngine
    let account: AccountModel
    private var started = false

    init(library: LibraryStore, gateway: AIGateway, remote: SyncRemote, auth: AppAuthServing, premium: PremiumEntitlementServing) {
        self.library = library
        ai = AIModel(gateway: gateway, library: library)
        sync = SyncEngine(store: library, remote: remote)
        account = AccountModel(auth: auth, premiumService: premium, sync: sync, ai: ai)
        library.onLocalChange = { [weak sync] in sync?.scheduleSync() }
    }

    static func live() -> AppEnvironment {
        let database: LibraryDatabase
        do {
            database = try LibraryDatabase(url: LibraryDatabase.defaultURL)
        } catch {
            // A database that can't open must not stop the app; work in memory this launch.
            database = try! LibraryDatabase(url: nil)
        }
        let environment = AppEnvironment(
            library: LibraryStore(database: database),
            gateway: .live,
            remote: FirestoreRemote(),
            auth: FirebaseAuthService.shared,
            premium: PremiumEntitlementService.shared
        )
        let (account, ai) = (environment.account, environment.ai)
        Speaker.shared.naturalVoices = NaturalVoiceSource(
            isOpen: { account.allows(.listen) && ai.isAllowed },
            isAllowed: { ai.isAllowed },
            fetch: { text, voice in try await EchoknotAPIClient.live.speak(text: text, voice: voice) }
        )
        return environment
    }

    func start() async {
        guard !started else { return }
        started = true
        await LegacyMigration.runIfNeeded(store: library)
        account.start()
        ai.refreshQuota()
        ai.resumePendingFills()
    }
}

/// Unit tests run inside the app; the host then shows nothing and touches no live services.
private let isRunningUnitTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

@main
struct EchoknotApp: App {
    @State private var environment: AppEnvironment?

    init() {
        FirebaseBootstrap.configureIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            if isRunningUnitTests {
                Color.clear
            } else if let environment {
                RootView(environment: environment)
            } else {
                Color.paper
                    .ignoresSafeArea()
                    .task { environment = AppEnvironment.live() }
            }
        }
    }
}
