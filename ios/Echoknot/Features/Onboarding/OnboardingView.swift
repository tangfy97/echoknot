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
                    HStack {
                        Text(language.displayName)
                            .foregroundStyle(.primary)
                        Spacer()
                        if library.preferences.learningLanguage == language {
                            Image(systemName: "checkmark")
                                .foregroundStyle(.tint)
                                .accessibilityLabel("Selected")
                        }
                    }
                }
                .listRowBackground(Palette.surface)
            }
            .libraryBackground()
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

                Text("Echoknot can write meanings, examples and short stories for you. To do that, the words you ask about are sent to Echoknot's server and processed by Alibaba Cloud's Qwen model.")
                    .font(.body)

                Text("You can change this any time in Settings.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondaryText)

                Link("Privacy policy", destination: Links.privacy)
                    .font(.subheadline)
            }
            .padding(24)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Palette.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            BottomAction {
                VStack(spacing: 4) {
                    Button("Allow AI") { decide(.granted) }
                        .buttonStyle(.primary)
                    Button("Not now") { decide(.declined) }
                        .frame(minHeight: 44)
                }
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
