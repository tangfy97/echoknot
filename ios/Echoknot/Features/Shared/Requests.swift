import SwiftUI

/// A page any screen can ask for: the paywall, or the AI question.
enum PageRequest: Identifiable {
    case paywall(PremiumFeature?)
    case consent(then: () -> Void)

    var id: String {
        switch self {
        case .paywall: "paywall"
        case .consent: "consent"
        }
    }
}

extension View {
    /// Answers `showPaywall` and `requestAIConsent` from everything inside, over that content. The
    /// root has one; so does every sheet whose content can ask, because a page behind a sheet can't
    /// present until the sheet is gone.
    func hostsRequests() -> some View { modifier(OwnedRequestHost()) }

    /// The same, for a screen that also opens or closes the page itself.
    func hostsRequests(_ request: Binding<PageRequest?>) -> some View { modifier(RequestHost(request: request)) }
}

private struct OwnedRequestHost: ViewModifier {
    @State private var request: PageRequest?

    func body(content: Content) -> some View { content.hostsRequests($request) }
}

private struct RequestHost: ViewModifier {
    @Binding var request: PageRequest?
    @Environment(AIModel.self) private var ai
    /// What to do once the AI question is answered with yes and its page is gone.
    @State private var afterConsent: (() -> Void)?

    func body(content: Content) -> some View {
        content
            .environment(\.showPaywall) { request = .paywall($0) }
            .environment(\.requestAIConsent) { request = .consent(then: $0) }
            .sheet(item: $request, onDismiss: {
                let action = afterConsent
                afterConsent = nil
                if ai.isAllowed { action?() }
            }) { page in
                switch page {
                case let .paywall(feature):
                    PaywallView(feature: feature)
                case let .consent(then):
                    AIConsentView {
                        afterConsent = then
                        request = nil
                    }
                    .presentationDetents([.large])
                }
            }
    }
}
