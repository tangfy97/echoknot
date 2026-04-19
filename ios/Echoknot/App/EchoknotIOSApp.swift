import SwiftUI

@main
struct EchoknotIOSApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var controller: AppController

    init() {
        let warmState = AppStorage.warmStartState()
        _controller = State(initialValue: AppController(initialState: warmState))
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
