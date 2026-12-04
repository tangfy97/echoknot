import SwiftUI

enum Links {
    static let privacy = URL(string: "https://tang-spark.no/echoknot-support#privacy")!
    static let terms = URL(string: "https://tang-spark.no/echoknot-support#terms")!
    static let support = URL(string: "https://tang-spark.no/echoknot-support")!
}

/// First launch: the learning language, then whether to use AI. Ends by opening Capture.
struct OnboardingView: View {
    let onFinish: (_ openCapture: Bool) -> Void

    @Environment(LibraryStore.self) private var library
    @State private var path: [Step] = []

    private enum Step: Hashable {
        case consent
    }

    var body: some View {
        NavigationStack(path: $path) {
            List(LearningLanguage.choices()) { language in
                Button {
                    library.updatePreferences { $0.learningLanguage = language }
                    path.append(.consent)
                } label: {
                    HStack(alignment: .firstTextBaseline) {
                        Text(language.displayName)
                            .foregroundStyle(Color.ink)
                        Spacer()
                        // The language's own name, so it's recognisable in any interface language.
                        if language.nativeName != language.displayName {
                            Text(language.nativeName)
                                .font(.story)
                                .foregroundStyle(Color.muted)
                        }
                        if library.preferences.learningLanguage == language {
                            Image(systemName: "checkmark")
                                .foregroundStyle(.tint)
                                .accessibilityLabel("Selected")
                        }
                    }
                }
                .listRowBackground(Color.card)
            }
            .paperBackground()
            .navigationTitle("What are you learning?")
            .navigationDestination(for: Step.self) { _ in
                AIConsentView {
                    library.updatePreferences { $0.onboardingCompleted = true }
                    onFinish(true)
                }
            }
        }
    }
}

/// Asks before any word leaves the device for AI. Says what is sent and where.
struct AIConsentView: View {
    let onDone: () -> Void

    @Environment(LibraryStore.self) private var library

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Image(systemName: "sparkles")
                    .font(.largeTitle)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)

                Text("Use AI to fill in words?")
                    .font(.system(.largeTitle, design: .serif).weight(.semibold))

                Text("Echoknot can write meanings, examples and short stories for you, and read them in a natural voice. To do that, the words you ask about are sent to Echoknot's server and processed by Alibaba Cloud's Qwen model, and what you play is read by Microsoft Azure.")
                    .font(.body)

                Text("You can change this any time in Settings.")
                    .font(.subheadline)
                    .foregroundStyle(Color.muted)

                Link("Privacy policy", destination: Links.privacy)
                    .font(.subheadline)
            }
            .padding(24)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Color.paper.ignoresSafeArea())
        .floatingBar {
            VStack(spacing: 0) {
                ActionBar {
                    Button("Allow AI") { decide(.granted) }
                }
                Button("Not now") { decide(.declined) }
                    .font(.body.weight(.medium))
                    .tint(Color.clay)
                    .frame(minHeight: 44)
                    .padding(.bottom, 8)
            }
        }
        .navigationBarBackButtonHidden(false)
        .interactiveDismissDisabled()
    }

    private func decide(_ consent: AIConsent) {
        library.updatePreferences { $0.aiConsent = consent }
        onDone()
    }
}
