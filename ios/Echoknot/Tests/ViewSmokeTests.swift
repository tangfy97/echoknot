import AuthenticationServices
import SwiftUI
import XCTest
@testable import Echoknot

/// Renders every screen with sample data, in both appearances and at the largest
/// accessibility text size, to catch crashes and layout assertions.
@MainActor
final class ViewSmokeTests: XCTestCase {
    private final class NoAuth: AppAuthServing {
        var currentSession: AppAccountSession = .signedOut
        var anyUserID: String? { nil }
        func startObserving(_ onChange: @escaping @MainActor (AppAccountSession) -> Void) {}
        func signInWithApple() async throws -> AppAccountSession { .signedOut }
        func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) {}
        func completeAppleSignIn(_ authorization: ASAuthorization) async throws -> AppAccountSession { .signedOut }
        func signOut() throws {}
        func deleteAccount(deleteCloudData: @escaping (String) async throws -> Void) async throws {}
    }

    private final class NoPremium: PremiumEntitlementServing {
        var currentState: PremiumAccessState = .freeTier
        var isEligibleForTrial: Bool { true }
        func startObserving(_ onChange: @escaping @MainActor (PremiumAccessState) -> Void) {}
        func restorePurchases() async throws -> PremiumAccessState { currentState }
        func refresh() async {}
        func currentProof() async -> PremiumProof? { nil }
    }

    private func environment(seed: Bool = true) -> AppEnvironment {
        let library = makeLibrary(now: SteppingClock().next)
        if seed {
            library.updatePreferences {
                $0.onboardingCompleted = true
                $0.aiConsent = .granted
            }
            for (word, translation, pos) in [("fiets", "bicycle", WordPartOfSpeech.noun), ("lopen", "to walk", .verb), ("gezellig", "cozy", .adjective), ("misschien", "", .adverb)] {
                library.addKnot(Knot(
                    word: word, language: .dutch, translation: translation,
                    example: "Ik neem de \(word) mee.", exampleTranslation: "I bring it.",
                    context: "Station", tags: ["travel"],
                    grammar: WordGrammarInfo(partOfSpeech: pos, article: pos == .noun ? "de" : "", pluralForm: "fietsen"),
                    details: KnotDetails(exampleClauses: ["op de fiets"], etymology: "Unknown", synonyms: ["rijwiel"])
                ))
            }
            library.addEcho(Echo(language: .dutch, story: "Ik neem de fiets naar het station. Het is gezellig.", translation: "I take the bike.", knotIDs: [], words: ["fiets", "gezellig"], isFavorite: true))
            library.addEcho(Echo(language: .dutch, story: "Misschien lopen we.", translation: "", knotIDs: [], words: ["lopen"]))
        }
        return AppEnvironment(library: library, gateway: .offlineStub, remote: FakeRemote(), auth: NoAuth(), premium: NoPremium())
    }

    private func render<V: View>(_ view: V, environment env: AppEnvironment) {
        for scheme in [ColorScheme.light, .dark] {
            for size in [DynamicTypeSize.large, .accessibility3] {
                let host = UIHostingController(rootView: view
                    .environment(env.library)
                    .environment(env.ai)
                    .environment(env.sync)
                    .environment(env.account)
                    .environment(\.colorScheme, scheme)
                    .environment(\.dynamicTypeSize, size))
                host.view.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
                host.view.layoutIfNeeded()
                XCTAssertNotNil(host.view)
            }
        }
    }

    func testRoot() { let env = environment(); render(RootView(environment: env), environment: env) }
    func testRootFirstLaunch() { let env = environment(seed: false); render(RootView(environment: env), environment: env) }
    func testToday() { render(TodayView(), environment: environment()) }
    func testTodayEmpty() { render(TodayView(), environment: environment(seed: false)) }
    func testWordbook() { render(WordbookView(), environment: environment()) }

    func testKnotDetail() {
        let env = environment()
        render(NavigationStack { KnotDetailView(knotID: env.library.knots[0].id) }, environment: env)
    }

    func testKnotEditor() {
        let env = environment()
        render(KnotEditorView(mode: .create), environment: env)
        render(KnotEditorView(mode: .edit(env.library.knots[0])), environment: env)
    }

    func testEcho() { render(EchoView(), environment: environment()) }
    func testEchoNotEnoughWords() { render(EchoView(), environment: environment(seed: false)) }
    func testStoryReader() {
        let env = environment()
        let knots = Array(env.library.knots.prefix(2))
        env.library.addEcho(Echo(language: .dutch, story: "De fiets is gezellig, echt gezellig.", translation: "The bike is cozy.", knotIDs: knots.map(\.id), words: knots.map(\.word)))
        render(NavigationStack { StoryReaderView(echoID: env.library.echoes[0].id) }, environment: env)
    }

    func testWordPicker() {
        let env = environment()
        render(WordPickerView(selection: .constant([env.library.knots[0].id]), maximum: 8), environment: env)
    }

    func testMatchWords() {
        let env = environment()
        render(TieGameView(), environment: env)
        render(TieGameView(), environment: environment(seed: false))
    }

    func testWordCard() { render(WordCardView(knot: environment().library.knots[0]), environment: environment()) }

    func testPhotoWords() {
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 300, height: 400)).image { _ in }
        render(PhotoWordsView(photo: photo, language: .dutch), environment: environment())
    }
    func testSettings() { render(SettingsView(), environment: environment()) }
    func testPaywall() {
        for feature in [nil] + PremiumFeature.allCases.map(Optional.some) {
            render(PaywallView(feature: feature), environment: environment())
        }
        render(PaywallView(feature: .listen), environment: environment(seed: false))
    }
    func testPremiumWelcome() { render(PremiumWelcomeView {}, environment: environment()) }
    func testOnboarding() { render(OnboardingView(), environment: environment(seed: false)) }
    func testConsent() { render(NavigationStack { AIConsentView {} }, environment: environment(seed: false)) }
}
