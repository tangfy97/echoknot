import FirebaseCore
import SwiftUI

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        if FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }
        return true
    }
}

@main
struct EchoknotIOSApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @State private var controller: AppController

    init() {
        if FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }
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
