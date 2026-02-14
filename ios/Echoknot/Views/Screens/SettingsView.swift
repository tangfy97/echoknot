import SwiftUI

struct SettingsView: View {
    let settings: AppSettings
    let locale: AppLocale
    let showStoryCard: Bool
    let onSaveLanguage: (String) -> Void
    let onToggleRecentPreview: (Bool) -> Void
    let onToggleStoryCard: (Bool) -> Void
    let onReplayWalkthrough: () -> Void
    let onHideStoryCard: () -> Void
    let onSaveAppLanguage: (AppLanguagePreference) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(I18n.t(locale, "settings_title"))
                    .font(.system(size: 34, weight: .bold, design: .rounded))

                settingsPickerRow(
                    title: learningLanguageTitle,
                    selectedText: UIHelpers.learningLanguageLabel(settings.targetLanguage, locale: locale)
                ) {
                    ForEach(UIHelpers.learningLanguageOptions, id: \.self) { language in
                        Button(UIHelpers.learningLanguageLabel(language, locale: locale)) {
                            onSaveLanguage(language)
                        }
                    }
                }

                settingsPickerRow(
                    title: I18n.t(locale, "settings_app_language"),
                    selectedText: appLanguageLabel(settings.appLanguage)
                ) {
                    Button(I18n.t(locale, "lang_system")) { onSaveAppLanguage(.system) }
                    Button(I18n.t(locale, "lang_english")) { onSaveAppLanguage(.en) }
                    Button(I18n.t(locale, "lang_zh_cn")) { onSaveAppLanguage(.zhCN) }
                    Button(I18n.t(locale, "lang_zh_tw")) { onSaveAppLanguage(.zhTW) }
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text(I18n.t(locale, "settings_dashboard_layout"))
                        .font(.headline)

                    toggleRow(
                        title: I18n.t(locale, "settings_recent_preview"),
                        subtitle: I18n.t(locale, "settings_recent_preview_desc"),
                        isOn: Binding(get: { settings.showRecentPreview }, set: onToggleRecentPreview)
                    )

                    toggleRow(
                        title: I18n.t(locale, "settings_story_card"),
                        subtitle: storyCardSubtitle,
                        isOn: Binding(get: { settings.showStoryCard }, set: onToggleStoryCard)
                    )

                    Button(I18n.t(locale, "settings_replay_walkthrough")) {
                        onReplayWalkthrough()
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(AppTheme.cardBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(AppTheme.orange, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .buttonStyle(.plain)
                }
                .flatCard()

                if showStoryCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(I18n.t(locale, "story_title"))
                                    .font(.headline)
                                UIHelpers.renderBrandAwareText(I18n.t(locale, "story_body", ["brand": "Echoknot"]))
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.textPrimary)
                            }
                            Spacer()
                            Button {
                                onHideStoryCard()
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 13, weight: .semibold))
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
                    }
                    .flatCard()
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(I18n.t(locale, "settings_reliability_title"))
                        .font(.headline)
                    Text(I18n.t(locale, "settings_reliability_body"))
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .flatCard()

                VStack(alignment: .leading, spacing: 8) {
                    Text(I18n.t(locale, "settings_cost_title"))
                        .font(.headline)
                        .foregroundStyle(AppTheme.orange)
                    Text(I18n.t(locale, "settings_cost_body"))
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textPrimary)
                    if settings.aiQuotaExceeded {
                        Text(I18n.t(locale, "settings_cost_quota"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.orange)
                    }
                }
                .flatCard()

                AppFooterView(locale: locale)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 96)
        }
    }

    @ViewBuilder
    private func settingsPickerRow<MenuContent: View>(title: String, selectedText: String, @ViewBuilder menu: () -> MenuContent) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.headline)
            Spacer()
            Menu {
                menu()
            } label: {
                HStack(spacing: 6) {
                    Text(selectedText)
                        .font(.subheadline)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(AppTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(AppTheme.cardBorder, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .foregroundStyle(AppTheme.textPrimary)
        }
        .flatCard()
    }

    @ViewBuilder
    private func toggleRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(AppTheme.orange)
        }
        .padding(10)
        .background(AppTheme.cardBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(AppTheme.cardBorder, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var learningLanguageTitle: String {
        switch locale {
        case .en:
            return "Learning language"
        case .zhCN:
            return "学习语言"
        case .zhTW:
            return "學習語言"
        }
    }

    private var storyCardSubtitle: String {
        switch locale {
        case .en:
            return "Show the Echoknot story card in this page."
        case .zhCN:
            return "在本页显示 Echoknot 故事卡片。"
        case .zhTW:
            return "在本頁顯示 Echoknot 故事卡片。"
        }
    }

    private func appLanguageLabel(_ language: AppLanguagePreference) -> String {
        switch language {
        case .system:
            return I18n.t(locale, "lang_system")
        case .en:
            return I18n.t(locale, "lang_english")
        case .zhCN:
            return I18n.t(locale, "lang_zh_cn")
        case .zhTW:
            return I18n.t(locale, "lang_zh_tw")
        }
    }
}
