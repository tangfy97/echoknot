import SwiftUI

struct WalkthroughOverlayView: View {
    struct StepItem {
        let title: String
        let body: String
        let isLanguageStep: Bool
        let isProficiencyStep: Bool
        let route: AppController.Screen
    }

    let locale: AppLocale
    let currentTargetLanguage: String
    let currentProficiencyLevel: AppProficiencyLevel
    let onSetTargetLanguage: (String) -> Void
    let onSetProficiencyLevel: (AppProficiencyLevel) -> Void
    let onClose: (Bool) -> Void
    let onNavigate: (AppController.Screen) -> Void

    @State private var step = 0
    @State private var selectedLearningLanguage: String
    @State private var selectedProficiencyLevel: AppProficiencyLevel
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var isRegularWidth: Bool { horizontalSizeClass == .regular }

    init(
        locale: AppLocale,
        currentTargetLanguage: String,
        currentProficiencyLevel: AppProficiencyLevel,
        onSetTargetLanguage: @escaping (String) -> Void,
        onSetProficiencyLevel: @escaping (AppProficiencyLevel) -> Void,
        onClose: @escaping (Bool) -> Void,
        onNavigate: @escaping (AppController.Screen) -> Void
    ) {
        self.locale = locale
        self.currentTargetLanguage = currentTargetLanguage
        self.currentProficiencyLevel = currentProficiencyLevel
        self.onSetTargetLanguage = onSetTargetLanguage
        self.onSetProficiencyLevel = onSetProficiencyLevel
        self.onClose = onClose
        self.onNavigate = onNavigate
        _selectedLearningLanguage = State(initialValue: currentTargetLanguage)
        _selectedProficiencyLevel = State(initialValue: currentProficiencyLevel)
    }

    private var steps: [StepItem] {
        [
            StepItem(
                title: I18n.t(locale, "walkthrough_title_0"),
                body: I18n.t(locale, "walkthrough_body_0"),
                isLanguageStep: true,
                isProficiencyStep: false,
                route: .settings
            ),
            StepItem(
                title: I18n.t(locale, "walkthrough_title_proficiency"),
                body: I18n.t(locale, "walkthrough_body_proficiency"),
                isLanguageStep: false,
                isProficiencyStep: true,
                route: .settings
            ),
            StepItem(
                title: I18n.t(locale, "walkthrough_title_1"),
                body: I18n.t(locale, "walkthrough_body_1"),
                isLanguageStep: false,
                isProficiencyStep: false,
                route: .dashboard
            ),
            StepItem(
                title: I18n.t(locale, "walkthrough_title_2"),
                body: I18n.t(locale, "walkthrough_body_2", ["brand": "Echoknot"]),
                isLanguageStep: false,
                isProficiencyStep: false,
                route: .add
            ),
            StepItem(
                title: I18n.t(locale, "walkthrough_title_3"),
                body: I18n.t(locale, "walkthrough_body_3"),
                isLanguageStep: false,
                isProficiencyStep: false,
                route: .dictionary
            ),
            StepItem(
                title: I18n.t(locale, "walkthrough_title_4"),
                body: I18n.t(locale, "walkthrough_body_4"),
                isLanguageStep: false,
                isProficiencyStep: false,
                route: .echo
            )
        ]
    }

    private var current: StepItem {
        steps[step]
    }

    private var isLast: Bool {
        step == steps.count - 1
    }

    var body: some View {
        ZStack {
            AppTheme.pageBottom.opacity(0.62)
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
                            .padding(9)
                            .liquidPill(cornerRadius: 10)
                    }
                    .buttonStyle(.plain)
                }

                UIHelpers.renderBrandAwareText(current.body)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineSpacing(4)

                if current.isLanguageStep {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(I18n.t(locale, "walkthrough_pick_language"))
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        LazyVGrid(
                            columns: isRegularWidth
                                ? [GridItem(.adaptive(minimum: 160), spacing: 10)]
                                : [
                                    GridItem(.flexible(minimum: 0, maximum: .infinity), spacing: 10),
                                    GridItem(.flexible(minimum: 0, maximum: .infinity), spacing: 10)
                                ],
                            spacing: 10
                        ) {
                            ForEach(UIHelpers.learningLanguageOptions(for: locale, include: selectedLearningLanguage), id: \.self) { language in
                                Button {
                                    selectedLearningLanguage = language
                                } label: {
                                    HStack(spacing: 10) {
                                        Text(UIHelpers.learningLanguageFlag(language))
                                            .font(.title3)
                                        Text(UIHelpers.learningLanguageLabel(language, locale: locale))
                                            .font(.footnote.weight(.medium))
                                            .foregroundStyle(AppTheme.textPrimary)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                        Spacer(minLength: 0)
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(selectedLearningLanguage == language ? AppTheme.orange : AppTheme.cardBorder, lineWidth: selectedLearningLanguage == language ? 1.4 : 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .flatCard()
                }

                if current.isProficiencyStep {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(I18n.t(locale, "walkthrough_pick_proficiency"))
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(AppProficiencyLevel.allCases, id: \.self) { level in
                                Button {
                                    selectedProficiencyLevel = level
                                } label: {
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(proficiencyTitle(level))
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(AppTheme.textPrimary)
                                            Text(proficiencyDescription(level))
                                                .font(.caption)
                                                .foregroundStyle(AppTheme.textSecondary)
                                                .lineLimit(2)
                                        }
                                        Spacer(minLength: 0)
                                        Text(level.cefrLabel)
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(AppTheme.orangeStrong)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 5)
                                            .background(AppTheme.orange.opacity(0.16), in: Capsule(style: .continuous))
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(selectedProficiencyLevel == level ? AppTheme.orange : AppTheme.cardBorder, lineWidth: selectedProficiencyLevel == level ? 1.4 : 1)
                                    )
                                }
                                .buttonStyle(.plain)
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
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .liquidPill(cornerRadius: 10)
                        .buttonStyle(.plain)
                    }

                    Button {
                        if current.isLanguageStep {
                            onSetTargetLanguage(selectedLearningLanguage)
                        }
                        if current.isProficiencyStep {
                            onSetProficiencyLevel(selectedProficiencyLevel)
                        }
                        if isLast {
                            onClose(true)
                        } else {
                            step += 1
                        }
                    } label: {
                        if isLast {
                            UIHelpers.renderBrandAwareText(I18n.t(locale, "walkthrough_start", ["brand": "Echoknot"]))
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .liquidPill(cornerRadius: 10)
                                .foregroundStyle(AppTheme.textPrimary)
                        } else {
                            Text(I18n.t(locale, "walkthrough_next"))
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(AppTheme.orangeStrong, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .foregroundStyle(AppTheme.onAccent)
                        }
                    }
                    .buttonStyle(.plain)
                    .lineLimit(1)
                }
            }
            .padding(16)
            .frame(maxWidth: 560, alignment: .leading)
            .background(AppTheme.cardL2, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(AppTheme.cardBorder, lineWidth: 1)
            )
            .shadow(color: AppTheme.glassShadow.opacity(0.42), radius: 20, x: 0, y: 10)
            .padding(20)
        }
        .onAppear {
            onNavigate(current.route)
        }
        .onChange(of: step) { _, _ in
            onNavigate(current.route)
        }
    }

    private func proficiencyTitle(_ level: AppProficiencyLevel) -> String {
        switch level {
        case .beginnerA2:
            return I18n.t(locale, "settings_proficiency_beginner_a2")
        case .intermediateB1B2:
            return I18n.t(locale, "settings_proficiency_intermediate_b1b2")
        case .advancedC1:
            return I18n.t(locale, "settings_proficiency_advanced_c1")
        }
    }

    private func proficiencyDescription(_ level: AppProficiencyLevel) -> String {
        switch level {
        case .beginnerA2:
            return I18n.t(locale, "walkthrough_proficiency_desc_beginner")
        case .intermediateB1B2:
            return I18n.t(locale, "walkthrough_proficiency_desc_intermediate")
        case .advancedC1:
            return I18n.t(locale, "walkthrough_proficiency_desc_advanced")
        }
    }
}
