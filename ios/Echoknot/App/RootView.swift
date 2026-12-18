import CoreSpotlight
import SwiftUI

struct RootView: View {
    let environment: AppEnvironment

    private enum Tab: Hashable {
        case today, wordbook, echo, settings
    }

    @State private var tab: Tab = .today
    @State private var showCapture = false
    @State private var showConsent = false
    /// Bumped to put the cursor in Today's field, as onboarding ends.
    @State private var todayFieldRequest = 0
    /// A knot to open on Today, from a widget.
    @State private var todayKnotRequest: KnotRequest?
    /// The open paywall, and the feature that led to it.
    @State private var paywall: PaywallRequest?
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
        }
        .sheet(item: $paywall) { request in
            PaywallView(feature: request.feature)
        }
        .sheet(isPresented: $showConsent) {
            AIConsentView { showConsent = false }
                .presentationDetents([.large])
        }
        .fullScreenCover(isPresented: Binding(get: { needsOnboarding }, set: { _ in }), onDismiss: {
            // The first word goes where every word goes: Today's field.
            tab = .today
            todayFieldRequest += 1
        }) {
            OnboardingView()
        }
        .environment(\.openCapture) { showCapture = true }
        .environment(\.requestAIConsent) { showConsent = true }
        .environment(\.showPaywall) { feature in paywall = PaywallRequest(feature: feature) }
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
                showConsent = true
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else {
                if phase == .background { library.updateWidgets() }
                return
            }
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
            tab = .today
            todayKnotRequest = KnotRequest(id: id)
        }
        .onOpenURL { url in
            // echoknot://knot/<id>, from a widget.
            guard url.scheme == "echoknot", url.host() == "knot", let id = url.pathComponents.dropFirst().first,
                  library.knot(id: id) != nil else { return }
            tab = .today
            todayKnotRequest = KnotRequest(id: id)
        }
        .onReceive(NotificationCenter.default.publisher(for: .sharedWordsWaiting).receive(on: RunLoop.main)) { _ in
            importSharedWords()
        }
        .onReceive(NotificationCenter.default.publisher(for: .captureRequested).receive(on: RunLoop.main)) { _ in
            focusCapture()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            environment.ai.refreshQuota()
        }
    }

    /// The capture control: Today, with the cursor in its field.
    private func focusCapture() {
        CaptureIntent.isPending = false
        guard !needsOnboarding else { return }
        paywall = nil
        showCapture = false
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

private struct PaywallRequest: Identifiable {
    let id = UUID()
    let feature: PremiumFeature?
}
