import SwiftUI

@main
struct EchoknotIOSApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var controller = AppController()

    var body: some Scene {
        WindowGroup {
            RootContainerView(controller: controller)
                .onChange(of: scenePhase) { _, nextPhase in
                    guard nextPhase == .inactive || nextPhase == .background else { return }
                    Task {
                        await controller.flushPersistence()
                    }
                }
        }
    }
}
