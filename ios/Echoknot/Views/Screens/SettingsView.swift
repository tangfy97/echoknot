import SwiftUI
import UIKit

struct SettingsView: View {
    let settings: AppSettings
    let locale: AppLocale
    let showStoryCard: Bool
    let showReliabilityNote: Bool
    let knotCount: Int
    let favoriteEchoCount: Int
    let onSaveLanguage: (String) -> Void
    let onToggleRecentPreview: (Bool) -> Void
    let onToggleStoryCard: (Bool) -> Void
    let onReplayWalkthrough: () -> Void
    let onHideStoryCard: () -> Void
    let onDismissReliabilityNote: () -> Void
    let onSaveAppLanguage: (AppLanguagePreference) -> Void
    let onSaveThemeMode: (AppThemeMode) -> Void
    let onSaveFontScale: (AppFontScale) -> Void
    let onSaveProficiencyLevel: (AppProficiencyLevel) -> Void
    let onSaveEchoSentenceLimit: (Int) -> Void
    let onSaveRecentKnotsLimit: (Int) -> Void
    let onSaveAllKnotsCollapsedLimit: (Int) -> Void
    let onExportKnots: (AppController.ExportFormat) -> URL?
    let onResetAllData: () -> Void

    @State private var exportShareItem: ExportShareItem?
    @State private var showExportError = false
    @State private var showResetDialog = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(I18n.t(locale, "settings_title"))
                    .font(AppTheme.pageHeaderFont)
                    .tracking(0.4)

                learningLanguageCard

                settingsPickerRow(
                    title: I18n.t(locale, "settings_app_language"),
                    selectedText: appLanguageLabel(settings.appLanguage)
                ) {
                    Button(I18n.t(locale, "lang_system")) { onSaveAppLanguage(.system) }
                    Button(I18n.t(locale, "lang_english")) { onSaveAppLanguage(.en) }
                    Button(I18n.t(locale, "lang_zh_cn")) { onSaveAppLanguage(.zhCN) }
                    Button(I18n.t(locale, "lang_zh_tw")) { onSaveAppLanguage(.zhTW) }
                }

                settingsPickerRow(
                    title: I18n.t(locale, "settings_theme"),
                    selectedText: themeModeLabel(settings.themeMode)
                ) {
                    ForEach(AppThemeMode.allCases, id: \.self) { mode in
                        Button(themeModeLabel(mode)) { onSaveThemeMode(mode) }
                    }
                }

                settingsPickerRow(
                    title: I18n.t(locale, "settings_proficiency_level"),
                    selectedText: proficiencyLevelLabel(settings.proficiencyLevel)
                ) {
                    ForEach(AppProficiencyLevel.allCases, id: \.self) { level in
                        Button(proficiencyLevelLabel(level)) {
                            onSaveProficiencyLevel(level)
                        }
                    }
                }

                settingsPickerRow(
                    title: I18n.t(locale, "settings_echo_sentence_limit"),
                    selectedText: I18n.t(locale, "settings_echo_sentence_limit_value", ["count": settings.echoSentenceLimit])
                ) {
                    ForEach(Array(5 ... 10), id: \.self) { count in
                        Button(I18n.t(locale, "settings_echo_sentence_limit_value", ["count": count])) {
                            onSaveEchoSentenceLimit(count)
                        }
                    }
                }

                settingsPickerRow(
                    title: I18n.t(locale, "settings_font_scale"),
                    selectedText: fontScaleLabel(settings.fontScale)
                ) {
                    ForEach(AppFontScale.allCases, id: \.self) { scale in
                        Button(fontScaleLabel(scale)) {
                            onSaveFontScale(scale)
                        }
                    }
                }

                exportCard
                resetCard

                VStack(alignment: .leading, spacing: 12) {
                    Text(I18n.t(locale, "settings_dashboard_layout"))
                        .font(.headline)

                    inlineSettingsPickerRow(
                        title: I18n.t(locale, "settings_recent_knots_count"),
                        selectedText: String(settings.recentKnotsVisibleCount)
                    ) {
                        ForEach([1, 2, 3, 4, 5], id: \.self) { count in
                            Button(String(count)) {
                                onSaveRecentKnotsLimit(count)
                            }
                        }
                    }

                    inlineSettingsPickerRow(
                        title: I18n.t(locale, "settings_all_knots_count"),
                        selectedText: String(settings.allKnotsCollapsedCount)
                    ) {
                        ForEach([5, 10, 15, 20, 30], id: \.self) { count in
                            Button(String(count)) {
                                onSaveAllKnotsCollapsedLimit(count)
                            }
                        }
                    }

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

                    Button {
                        onReplayWalkthrough()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "play.circle.fill")
                                .font(.system(size: 14, weight: .semibold))
                            Text(I18n.t(locale, "settings_replay_walkthrough"))
                                .font(.subheadline.weight(.semibold))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .foregroundStyle(AppTheme.textPrimary)
                        .liquidPill(cornerRadius: 12)
                    }
                    .buttonStyle(.plain)
                }
                .flatCard()

                if showStoryCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(I18n.t(locale, "story_title"))
                                    .font(.headline)

                                let lines = I18n.t(locale, "story_body", ["brand": "Echoknot"]).split(separator: "\n")
                                VStack(alignment: .leading, spacing: 6) {
                                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                                        UIHelpers.renderBrandAwareText(String(line))
                                            .font(.subheadline)
                                            .foregroundStyle(AppTheme.textPrimary)
                                            .lineSpacing(3)
                                    }
                                }

                                UIHelpers.renderBrandAwareText(I18n.t(locale, "story_koselig_note"))
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textSecondary)
                                    .padding(.top, 2)
                            }
                            Spacer()
                            Button {
                                onHideStoryCard()
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(AppTheme.textSecondary)
                                    .padding(8)
                                    .liquidPill(cornerRadius: 8)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .flatCard()
                }

                if showReliabilityNote {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(I18n.t(locale, "settings_reliability_title"))
                                .font(.headline)
                            Spacer()
                            Button(I18n.t(locale, "modal_close")) {
                                onDismissReliabilityNote()
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                            .buttonStyle(.plain)
                        }

                        Text(I18n.t(locale, "settings_reliability_body"))
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .flatCard()
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text(I18n.t(locale, "settings_data_privacy_title"))
                        .font(.headline)

                    Text(I18n.t(locale, "settings_data_privacy_body"))
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)

                    VStack(alignment: .leading, spacing: 6) {
                        privacyBullet(I18n.t(locale, "settings_data_privacy_point_local"))
                        privacyBullet(I18n.t(locale, "settings_data_privacy_point_ai"))
                        privacyBullet(I18n.t(locale, "settings_data_privacy_point_export"))
                        privacyBullet(I18n.t(locale, "settings_data_privacy_point_cloud"))
                    }
                }
                .flatCard()

                AppFooterView(locale: locale)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .sheet(item: $exportShareItem) { item in
            ShareSheet(activityItems: [item.url])
        }
        .confirmationDialog(
            I18n.t(locale, "settings_reset_confirm_title"),
            isPresented: $showResetDialog,
            titleVisibility: .visible
        ) {
            Button(I18n.t(locale, "settings_reset_button"), role: .destructive) {
                onResetAllData()
            }
            Button(I18n.t(locale, "modal_close"), role: .cancel) {}
        } message: {
            Text(I18n.t(locale, "settings_reset_confirm_body"))
        }
        .alert(
            I18n.t(locale, "settings_export_failed_title"),
            isPresented: $showExportError
        ) {
            Button(I18n.t(locale, "modal_close"), role: .cancel) {}
        } message: {
            Text(I18n.t(locale, "settings_export_failed_body"))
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
                        .font(.footnote)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .liquidPill(cornerRadius: 10)
            }
            .foregroundStyle(AppTheme.textPrimary)
        }
        .flatCard()
    }

    private var learningLanguageCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text(learningLanguageTitle)
                    .font(.headline)
                Spacer()
                Menu {
                    ForEach(UIHelpers.learningLanguageOptions(for: locale, include: settings.targetLanguage), id: \.self) { language in
                        Button(UIHelpers.learningLanguageLabel(language, locale: locale)) {
                            onSaveLanguage(language)
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(UIHelpers.learningLanguageLabel(settings.targetLanguage, locale: locale))
                            .font(.footnote)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.semibold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .liquidPill(cornerRadius: 10)
                }
                .foregroundStyle(AppTheme.textPrimary)
            }

            HStack(alignment: .top, spacing: 7) {
                Text("•")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(.top, 1)
                Text(I18n.t(locale, "settings_learning_language_note"))
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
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
        .padding(11)
        .liquidPill(cornerRadius: 12)
    }

    @ViewBuilder
    private func inlineSettingsPickerRow<MenuContent: View>(title: String, selectedText: String, @ViewBuilder menu: () -> MenuContent) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.subheadline.weight(.medium))
            Spacer()
            Menu {
                menu()
            } label: {
                HStack(spacing: 6) {
                    Text(selectedText)
                        .font(.footnote)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .liquidPill(cornerRadius: 10)
            }
            .foregroundStyle(AppTheme.textPrimary)
        }
    }

    private var exportCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(I18n.t(locale, "settings_export_title"))
                .font(.headline)

            Text(I18n.t(locale, "settings_export_body"))
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)

            VStack(alignment: .leading, spacing: 8) {
                exportFormatButton(
                    title: I18n.t(locale, "settings_export_json_button"),
                    systemImage: "doc.text",
                    format: .json
                )
                exportFormatButton(
                    title: I18n.t(locale, "settings_export_pdf_button"),
                    systemImage: "doc.richtext",
                    format: .pdf
                )
            }

            if knotCount == 0 && favoriteEchoCount == 0 {
                Text(I18n.t(locale, "settings_export_empty"))
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .flatCard()
    }

    private var resetCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(I18n.t(locale, "settings_reset_title"))
                .font(.headline)

            Text(I18n.t(locale, "settings_reset_body"))
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)

            Button {
                showResetDialog = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "trash")
                        .font(.system(size: 14, weight: .semibold))
                    Text(I18n.t(locale, "settings_reset_button"))
                        .font(.subheadline.weight(.semibold))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .foregroundStyle(.red)
                .liquidPill(cornerRadius: 12)
            }
            .buttonStyle(.plain)
        }
        .flatCard()
    }

    @ViewBuilder
    private func exportFormatButton(title: String, systemImage: String, format: AppController.ExportFormat) -> some View {
        Button {
            exportKnots(format)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
                    .font(.subheadline.weight(.semibold))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .foregroundStyle(AppTheme.textPrimary)
            .liquidPill(cornerRadius: 12)
        }
        .buttonStyle(.plain)
        .disabled(knotCount == 0 && favoriteEchoCount == 0)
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
            return "Show the story card in this page."
        case .zhCN:
            return "在本页显示故事卡片。"
        case .zhTW:
            return "在本頁顯示故事卡片。"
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

    private func fontScaleLabel(_ scale: AppFontScale) -> String {
        switch scale {
        case .standard:
            return I18n.t(locale, "settings_font_scale_standard")
        case .large:
            return I18n.t(locale, "settings_font_scale_large")
        case .largest:
            return I18n.t(locale, "settings_font_scale_largest")
        }
    }

    private func themeModeLabel(_ mode: AppThemeMode) -> String {
        switch mode {
        case .light: return I18n.t(locale, "theme_light")
        case .dark:  return I18n.t(locale, "theme_dark")
        }
    }

    private func proficiencyLevelLabel(_ level: AppProficiencyLevel) -> String {
        switch level {
        case .beginnerA2:
            return I18n.t(locale, "settings_proficiency_beginner_a2")
        case .intermediateB1B2:
            return I18n.t(locale, "settings_proficiency_intermediate_b1b2")
        case .advancedC1:
            return I18n.t(locale, "settings_proficiency_advanced_c1")
        }
    }

    private func exportKnots(_ format: AppController.ExportFormat) {
        guard knotCount > 0 || favoriteEchoCount > 0 else { return }
        guard let fileURL = onExportKnots(format) else {
            showExportError = true
            return
        }
        exportShareItem = ExportShareItem(url: fileURL)
    }

    @ViewBuilder
    private func privacyBullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Text("•")
                .font(.caption.weight(.bold))
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.top, 1)
            Text(text)
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ExportShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

private struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
