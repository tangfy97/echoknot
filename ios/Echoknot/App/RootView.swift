import SwiftUI

struct RootView: View {
    let environment: AppEnvironment

    private enum Tab: Hashable {
        case today, wordbook, echo, settings
    }

    @State private var tab: Tab = .today
    @State private var showCapture = false
    @State private var showConsent = false
    @Environment(\.scenePhase) private var scenePhase

    private var library: LibraryStore { environment.library }
    private var needsOnboarding: Bool { !library.preferences.onboardingCompleted }

    var body: some View {
        TabView(selection: $tab) {
            TodayView()
                .tabItem { Label("Today", systemImage: "sun.max") }
                .tag(Tab.today)
            WordbookView()
                .tabItem { Label("Wordbook", systemImage: "character.book.closed") }
                .tag(Tab.wordbook)
            EchoView()
                .tabItem { Label("Echo", systemImage: "quote.bubble") }
                .tag(Tab.echo)
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(Tab.settings)
        }
        .sheet(isPresented: $showCapture) {
            KnotEditorView(mode: .create)
        }
        .sheet(isPresented: $showConsent) {
            AIConsentView { showConsent = false }
                .presentationDetents([.large])
        }
        .fullScreenCover(isPresented: Binding(get: { needsOnboarding }, set: { _ in })) {
            OnboardingView { openCaptureAfterOnboarding in
                if openCaptureAfterOnboarding { showCapture = true }
            }
        }
        .environment(\.openCapture) { showCapture = true }
        .environment(\.requestAIConsent) { showConsent = true }
        .environment(environment.library)
        .environment(environment.ai)
        .environment(environment.sync)
        .environment(environment.account)
        .tint(Color.clay)
        .preferredColorScheme(library.preferences.theme.preferredColorScheme)
        .task {
            await environment.start()
            // 1.x users never answered the AI question; ask once.
            if library.preferences.onboardingCompleted, library.preferences.aiConsent == .undecided {
                showConsent = true
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            environment.ai.refreshQuota()
            environment.ai.resumePendingFills()
            environment.sync.scheduleSync()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            environment.ai.refreshQuota()
        }
    }
}
