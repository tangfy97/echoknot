import CoreSpotlight
import SwiftUI

struct RootView: View {
    let environment: AppEnvironment

    private enum Tab: Hashable {
        case today, wordbook, echo, settings
    }

    @State private var tab: Tab = .today
    @State private var showCapture = false
    /// Bumped to put the cursor in Today's field, as onboarding ends.
    @State private var todayFieldRequest = 0
    /// A knot to open on Today, from a widget.
    @State private var todayKnotRequest: KnotRequest?
    /// The open paywall or AI question.
    @State private var request: PageRequest?
    @State private var today = Calendar.current.startOfDay(for: .now)
    @Environment(\.scenePhase) private var scenePhase

    private var library: LibraryStore { environment.library }
    private var needsOnboarding: Bool { !library.preferences.onboardingCompleted }

    var body: some View {
        TabView(selection: $tab) {
            TodayView(fieldRequest: todayFieldRequest, knotRequest: todayKnotRequest)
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
                .hostsRequests()
        }
        .hostsRequests($request)
        .fullScreenCover(isPresented: Binding(get: { needsOnboarding }, set: { _ in }), onDismiss: {
            // The first word goes where every word goes: Today's field.
            tab = .today
            todayFieldRequest += 1
        }) {
            OnboardingView()
        }
        .environment(\.openCapture) { showCapture = true }
        .environment(\.today, today)
        .environment(environment.library)
        .environment(environment.ai)
        .environment(environment.sync)
        .environment(environment.account)
        .tint(Color.clay)
        .task {
            await environment.start()
            if CaptureIntent.isPending { focusCapture() }
            importSharedWords()
            library.updateWidgets()
            // 1.x users never answered the AI question; ask once.
            if library.preferences.onboardingCompleted, library.preferences.aiConsent == .undecided {
                request = .consent {}
            }
        }
        .onChange(of: library.preferences.aiConsent) { _, consent in
            // Words saved while AI was off get their meanings as soon as it's on.
            guard consent == .granted else { return }
            environment.ai.refreshQuota()
            environment.ai.resumePendingFills()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else {
                if phase == .background { library.updateWidgets() }
                return
            }
            turnDay()
            environment.ai.refreshQuota()
            importSharedWords()
            environment.ai.resumePendingFills()
            Task { await environment.account.refreshPremium() }
            environment.sync.scheduleSync()
        }
        .onContinueUserActivity(CSSearchableItemActionType) { activity in
            // A word picked in iPhone search.
            guard let id = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String,
                  library.knot(id: id) != nil else { return }
            openKnot(id)
        }
        .onOpenURL { url in
            // echoknot://knot/<id>, from a widget.
            guard url.scheme == "echoknot", url.host() == "knot", let id = url.pathComponents.dropFirst().first,
                  library.knot(id: id) != nil else { return }
            openKnot(id)
        }
        .onReceive(NotificationCenter.default.publisher(for: .sharedWordsWaiting).receive(on: RunLoop.main)) { _ in
            importSharedWords()
        }
        .onReceive(NotificationCenter.default.publisher(for: .captureRequested).receive(on: RunLoop.main)) { _ in
            focusCapture()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            turnDay()
            environment.ai.refreshQuota()
        }
    }

    private func turnDay() {
        let day = Calendar.current.startOfDay(for: .now)
        if day != today { today = day }
    }

    /// A word picked outside the app opens over whatever was asked for before.
    private func openKnot(_ id: String) {
        request = nil
        tab = .today
        todayKnotRequest = KnotRequest(id: id)
    }

    /// The capture control: Today, with the cursor in its field.
    private func focusCapture() {
        CaptureIntent.isPending = false
        // The capture sheet is already a place to type a word, and may hold one.
        guard !needsOnboarding, !showCapture else { return }
        request = nil
        tab = .today
        todayFieldRequest += 1
    }

    /// Words saved from other apps' share sheets join the library and get their meanings.
    private func importSharedWords() {
        for knot in library.importSharedWords() {
            environment.ai.fillAfterCapture(knotID: knot.id)
        }
    }
}

/// A knot to open, once: a new request each time, so the same knot can be asked for twice.
struct KnotRequest: Equatable {
    let id: String
    let token = UUID()
}
