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
    /// Must run before anything touches Firebase. `App.init` runs before the app delegate.
    static func configureIfNeeded() {
        guard FirebaseApp.app() == nil else { return }
        AppCheck.setAppCheckProviderFactory(EchoknotAppCheckProviderFactory())
        FirebaseApp.configure()
    }
}

@main
struct EchoknotIOSApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var controller: AppController

    init() {
        FirebaseBootstrap.configureIfNeeded()
        let warmState = AppStorage.warmStartState()
        _controller = State(initialValue: AppController(initialState: warmState))
    }

    var body: some Scene {
        WindowGroup {
            RootContainerView(controller: controller)
                .onChange(of: scenePhase) { _, nextPhase in
                    switch nextPhase {
                    case .active:
                        controller.refreshDailyAIQuotaIfNeeded()
                    case .inactive, .background:
                        Task {
                            await controller.flushPersistence()
                        }
                    @unknown default:
                        break
                    }
                }
        }
    }
}
