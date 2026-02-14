import SwiftUI

struct WalkthroughOverlayView: View {
    struct StepItem {
        let title: String
        let body: String
        let isLanguageStep: Bool
        let route: AppController.Screen
    }

    let locale: AppLocale
    let currentTargetLanguage: String
    let onSetTargetLanguage: (String) -> Void
    let onClose: (Bool) -> Void
    let onNavigate: (AppController.Screen) -> Void

    @State private var step = 0
    @State private var selectedLearningLanguage: String

    init(
        locale: AppLocale,
        currentTargetLanguage: String,
        onSetTargetLanguage: @escaping (String) -> Void,
        onClose: @escaping (Bool) -> Void,
        onNavigate: @escaping (AppController.Screen) -> Void
    ) {
        self.locale = locale
        self.currentTargetLanguage = currentTargetLanguage
        self.onSetTargetLanguage = onSetTargetLanguage
        self.onClose = onClose
        self.onNavigate = onNavigate
        _selectedLearningLanguage = State(initialValue: currentTargetLanguage)
    }

    private var steps: [StepItem] {
        [
            StepItem(
                title: I18n.t(locale, "walkthrough_title_0"),
                body: I18n.t(locale, "walkthrough_body_0"),
                isLanguageStep: true,
                route: .settings
            ),
            StepItem(
                title: I18n.t(locale, "walkthrough_title_1"),
                body: I18n.t(locale, "walkthrough_body_1"),
                isLanguageStep: false,
                route: .dashboard
            ),
            StepItem(
                title: I18n.t(locale, "walkthrough_title_2"),
                body: I18n.t(locale, "walkthrough_body_2", ["brand": "Echoknot"]),
                isLanguageStep: false,
                route: .add
            ),
            StepItem(
                title: I18n.t(locale, "walkthrough_title_3"),
                body: I18n.t(locale, "walkthrough_body_3"),
                isLanguageStep: false,
                route: .dashboard
            ),
            StepItem(
                title: I18n.t(locale, "walkthrough_title_4"),
                body: I18n.t(locale, "walkthrough_body_4"),
                isLanguageStep: false,
                route: .echo
            )
        ]
    }

    private var current: StepItem {
        steps[step]
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.25)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(I18n.t(locale, "walkthrough_badge").uppercased())
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                        Text(current.title)
                            .font(.title3.weight(.bold))
                    }
                    Spacer()
                    Button {
                        onClose(false)
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundStyle(AppTheme.textSecondary)
                            .padding(8)
                            .background(AppTheme.cardBackground)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(AppTheme.cardBorder, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }

                UIHelpers.renderBrandAwareText(current.body)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textPrimary)

                if current.isLanguageStep {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(I18n.t(locale, "walkthrough_pick_language"))
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
                            ForEach(UIHelpers.learningLanguageOptions, id: \.self) { language in
                                Button(UIHelpers.learningLanguageLabel(language, locale: locale)) {
                                    selectedLearningLanguage = language
                                }
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textPrimary)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .background(AppTheme.cardBackground)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(selectedLearningLanguage == language ? AppTheme.orange : AppTheme.cardBorder, lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }
                    .flatCard()
                }

                HStack(alignment: .center) {
                    Text(I18n.t(locale, "walkthrough_step_label", ["current": step + 1, "total": steps.count]))
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    if step > 0 {
                        Button(I18n.t(locale, "walkthrough_back")) {
                            step -= 1
                        }
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(AppTheme.cardBackground)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(AppTheme.cardBorder, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .buttonStyle(.plain)
                    }

                    Button(step == steps.count - 1 ? "Echoknot now" : I18n.t(locale, "walkthrough_next")) {
                        if current.isLanguageStep {
                            onSetTargetLanguage(selectedLearningLanguage)
                        }
                        if step == steps.count - 1 {
                            onClose(true)
                        } else {
                            step += 1
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(AppTheme.orange)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .buttonStyle(.plain)
                    .lineLimit(1)
                }
            }
            .padding(16)
            .frame(maxWidth: 560, alignment: .leading)
            .background(AppTheme.cardBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(AppTheme.cardBorder, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .padding(20)
        }
        .onAppear {
            onNavigate(current.route)
        }
        .onChange(of: step) { _, _ in
            onNavigate(current.route)
        }
    }
}
