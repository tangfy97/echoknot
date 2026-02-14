import SwiftUI

@main
struct EchoknotIOSApp: App {
    @StateObject private var controller = AppController()

    var body: some Scene {
        WindowGroup {
            RootContainerView(controller: controller)
        }
    }
}
