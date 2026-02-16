import SwiftUI

@main
struct EchoknotIOSApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var controller: AppController

    init() {
        let warmState = AppStorage.warmStartState()
        _controller = StateObject(wrappedValue: AppController(initialState: warmState))
    }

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
