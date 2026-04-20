import SwiftUI
import UIKit

// MARK: - SettingsView

struct SettingsView: View {
    let settings: AppSettings
    let accountSession: AppAccountSession
    let cloudSyncState: CloudSyncState
    let isAccountActionInFlight: Bool
    let premiumAccessState: PremiumAccessState
    let isPremiumActionInFlight: Bool
    let locale: AppLocale
    let showStoryCard: Bool
    let showReliabilityNote: Bool
    let knotCount: Int
    let favoriteEchoCount: Int
    let dailyAutoFillsUsed: Int
    let dailyAutoFillLimit: Int
    let dailyEchosUsed: Int
    let dailyEchoLimit: Int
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
    let onOpenEchoLab: () -> Void
    let onSignInWithApple: () -> Void
    let onSignOut: () -> Void
    let onSyncNow: () -> Void
    let onPurchasePremium: () -> Void
    let onRestorePremiumPurchases: () -> Void
    let onRedeemOfferCode: () -> Void
    let onRedeemInviteCode: (String) -> Bool
    let premiumHasInviteCodePath: Bool

    @Environment(\.colorScheme) private var colorScheme

    @State private var exportShareItem: ExportShareItem?
    @State private var showExportError = false
    @State private var showResetDialog = false
    @State private var showInviteCodeAlert = false
    @State private var inviteCodeInput = ""
    @State private var showInviteCodeError = false
    @State private var labTapCount = 0
    @State private var labTapResetTask: Task<Void, Never>?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(I18n.t(locale, "settings_title"))
                    .font(AppTheme.pageHeaderFont)
                    .tracking(0.4)
                    .onTapGesture {
                        handleLabSecretTap()
                    }

                // ── Card 1: Learning (language + level) ──────────────────
                learningCard

                // ── Card 2: Appearance (theme + app lang + text size) ────
                appearanceCard

                // ── Card 3: Echo AI settings ─────────────────────────────
                echoCard

                // ── Card 4: Account and sync ──────────────────────────────
                accountCard

                // ── Card 4b: AI daily usage (after account, natural reading order) ──
                aiUsageCard

                // ── Card 5: Dashboard layout ─────────────────────────────
                dashboardLayoutCard

                // ── Card 6: Data (export + reset) ────────────────────────
                dataCard

                // ── Card 7: About & Privacy ───────────────────────────────
                aboutCard

                // ── Optional: Reliability note ───────────────────────────
                if showReliabilityNote {
                    reliabilityCard
                }

                // ── Optional: Brand story ────────────────────────────────
                if showStoryCard {
                    storyCard
                }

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
        .alert(
            I18n.t(locale, "settings_invite_code_title"),
            isPresented: $showInviteCodeAlert
        ) {
            TextField(I18n.t(locale, "settings_invite_code_placeholder"), text: $inviteCodeInput)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.characters)
            Button(I18n.t(locale, "settings_invite_code_redeem")) {
                let success = onRedeemInviteCode(inviteCodeInput)
                inviteCodeInput = ""
                if !success { showInviteCodeError = true }
            }
            Button(I18n.t(locale, "modal_close"), role: .cancel) {
                inviteCodeInput = ""
            }
        } message: {
            Text(I18n.t(locale, "settings_invite_code_body"))
        }
        .alert(
            I18n.t(locale, "settings_invite_code_invalid_title"),
            isPresented: $showInviteCodeError
        ) {
            Button(I18n.t(locale, "modal_close"), role: .cancel) {}
        } message: {
            Text(I18n.t(locale, "settings_invite_code_invalid_body"))
        }
    }

    // MARK: – Card 1: Learning

    private var learningCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Prominent language picker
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
                    pickerChip(UIHelpers.learningLanguageLabel(settings.targetLanguage, locale: locale))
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

            cardDivider

            // Proficiency as a compact inline row
            inlinePickerRow(
                title: I18n.t(locale, "settings_proficiency_level"),
                value: proficiencyLevelLabel(settings.proficiencyLevel)
            ) {
                ForEach(AppProficiencyLevel.allCases, id: \.self) { level in
                    Button(proficiencyLevelLabel(level)) { onSaveProficiencyLevel(level) }
                }
            }
        }
        .flatCard()
    }

    // MARK: – Card 2: Appearance

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            cardSectionHeader(I18n.t(locale, "settings_theme"))  // "Appearance"

            inlinePickerRow(
                title: I18n.t(locale, "settings_theme"),
                value: themeModeLabel(settings.themeMode)
            ) {
                ForEach(AppThemeMode.allCases, id: \.self) { mode in
                    Button(themeModeLabel(mode)) { onSaveThemeMode(mode) }
                }
            }

            cardDivider

            inlinePickerRow(
                title: I18n.t(locale, "settings_app_language"),
                value: appLanguageLabel(settings.appLanguage)
            ) {
                Button(I18n.t(locale, "lang_system")) { onSaveAppLanguage(.system) }
                Button(I18n.t(locale, "lang_english")) { onSaveAppLanguage(.en) }
                Button(I18n.t(locale, "lang_zh_cn")) { onSaveAppLanguage(.zhCN) }
                Button(I18n.t(locale, "lang_zh_tw")) { onSaveAppLanguage(.zhTW) }
            }

            cardDivider

            inlinePickerRow(
                title: I18n.t(locale, "settings_font_scale"),
                value: fontScaleLabel(settings.fontScale)
            ) {
                ForEach(AppFontScale.allCases, id: \.self) { scale in
                    Button(fontScaleLabel(scale)) { onSaveFontScale(scale) }
                }
            }
        }
        .flatCard()
    }

    // MARK: – Card 3: Echo

    private var echoCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            cardSectionHeader(I18n.t(locale, "settings_section_echo"))

            inlinePickerRow(
                title: I18n.t(locale, "settings_echo_sentence_limit"),
                value: I18n.t(locale, "settings_echo_sentence_limit_value", ["count": settings.echoSentenceLimit])
            ) {
                ForEach(Array(5 ... 10), id: \.self) { count in
                    Button(I18n.t(locale, "settings_echo_sentence_limit_value", ["count": count])) {
                        onSaveEchoSentenceLimit(count)
                    }
                }
            }
        }
        .flatCard()
    }

    // MARK: – Card 3b: AI daily usage

    private var aiUsageCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            cardSectionHeader(I18n.t(locale, "settings_ai_usage"))

            VStack(alignment: .leading, spacing: 14) {
                // Auto-fill row
                quotaRow(
                    label: I18n.t(locale, "settings_ai_autofill_label"),
                    used: dailyAutoFillsUsed,
                    limit: dailyAutoFillLimit
                )

                // Echo generate row
                quotaRow(
                    label: I18n.t(locale, "settings_ai_echo_label"),
                    used: dailyEchosUsed,
                    limit: dailyEchoLimit
                )

                Text(I18n.t(locale, "settings_ai_usage_caption"))
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .padding(.vertical, 8)
        }
        .flatCard()
    }

    @ViewBuilder
    private func quotaRow(label: String, used: Int, limit: Int) -> some View {
        let exhausted = used >= limit
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(label)
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text("\(used) / \(limit)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(exhausted ? AppTheme.orangeStrong : AppTheme.textPrimary)
                    .contentTransition(.numericText())
                    .animation(.easeInOut(duration: 0.25), value: used)
            }
            ProgressView(value: Double(min(used, limit)), total: Double(limit))
                .tint(exhausted ? AppTheme.orange : AppTheme.orange.opacity(0.7))
                .animation(.easeInOut(duration: 0.4), value: used)
        }
    }

    // MARK: – Card 4: Account / Cloud Backup

    @ViewBuilder
    private var accountCard: some View {
        switch premiumAccessState {
        case .checking:
            premiumCheckingCard
        case let .unavailable(message):
            premiumUnavailableCard(message: message)
        case let .freeTier(productInfo):
            premiumUpsellCard(productInfo: productInfo)
        case .premium:
            premiumActiveCard
        case let .error(message):
            premiumErrorCard(message: message)
        }
    }

    // MARK: Checking state

    private var premiumCheckingCard: some View {
        HStack(spacing: 10) {
            ProgressView()
                .tint(AppTheme.textSecondary)
            Text(I18n.t(locale, "settings_premium_checking"))
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .flatCard()
    }

    // MARK: Unavailable state

    private func premiumUnavailableCard(message: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(I18n.t(locale, "settings_account_title"), systemImage: "icloud.slash")
                .font(.headline)
                .foregroundStyle(AppTheme.textSecondary)

            Text(I18n.t(locale, "settings_account_local_only_caption"))
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)

            if premiumHasInviteCodePath {
                Button {
                    showInviteCodeAlert = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "key.fill")
                            .font(.system(size: 12, weight: .semibold))
                        Text(I18n.t(locale, "settings_invite_code_cta"))
                            .font(.subheadline.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(AppTheme.orange)
                    )
                    .foregroundStyle(Color.white)
                }
                .springyButton(pressScale: 0.97)
            }
        }
        .flatCard()
    }

    // MARK: Free tier upsell card

    private func premiumUpsellCard(productInfo: PremiumProductInfo?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // ── Gradient banner ──────────────────────────────
            ZStack(alignment: .bottomLeading) {
                LinearGradient(
                    colors: [
                        AppTheme.orange.opacity(colorScheme == .dark ? 0.55 : 0.92),
                        AppTheme.orange.opacity(colorScheme == .dark ? 0.30 : 0.60)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Image(systemName: "crown.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color.white.opacity(0.88))
                            Text(I18n.t(locale, "settings_account_title").uppercased())
                                .font(.caption2.weight(.bold))
                                .tracking(0.8)
                                .foregroundStyle(Color.white.opacity(0.80))
                        }
                        Text(I18n.t(locale, "settings_account_locked_body"))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            // ── Benefit rows ─────────────────────────────────
            VStack(alignment: .leading, spacing: 10) {
                premiumBenefitRow(
                    icon: "icloud.and.arrow.up.fill",
                    text: I18n.t(locale, "settings_premium_benefit_1")
                )
                premiumBenefitRow(
                    icon: "arrow.triangle.2.circlepath",
                    text: I18n.t(locale, "settings_premium_benefit_2")
                )
                premiumBenefitRow(
                    icon: "checkmark.shield.fill",
                    text: I18n.t(locale, "settings_premium_benefit_3")
                )
            }
            .padding(.horizontal, 2)
            .padding(.top, 14)
            .padding(.bottom, 6)

            if let productInfo {
                Text(I18n.t(locale, "settings_account_premium_price", ["price": productInfo.displayPrice]))
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(.bottom, 10)
            }

            // ── Primary CTA ──────────────────────────────────
            Button {
                onPurchasePremium()
            } label: {
                HStack(spacing: 8) {
                    if isPremiumActionInFlight {
                        ProgressView()
                            .tint(Color.white)
                            .scaleEffect(0.85)
                    } else {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    Text(isPremiumActionInFlight
                         ? I18n.t(locale, "settings_premium_checking")
                         : I18n.t(locale, "settings_account_upgrade_button"))
                        .font(.headline)
                        .contentTransition(.identity)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(AppTheme.orange)
                )
                .foregroundStyle(Color.white)
                .shimmer(isActive: !isPremiumActionInFlight)
            }
            .disabled(isPremiumActionInFlight)
            .springyButton(pressScale: 0.96)
            .animation(.easeInOut(duration: 0.2), value: isPremiumActionInFlight)

            // ── Secondary actions ────────────────────────────
            HStack(spacing: 0) {
                Button(I18n.t(locale, "settings_account_redeem_code")) {
                    onRedeemOfferCode()
                }
                .font(.footnote)
                .foregroundStyle(AppTheme.textSecondary)

                Text(" · ")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.5))

                Button(I18n.t(locale, "settings_account_restore_purchase")) {
                    onRestorePremiumPurchases()
                }
                .font(.footnote)
                .foregroundStyle(AppTheme.textSecondary)
                .disabled(isPremiumActionInFlight)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 10)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            AppTheme.cardBackground.opacity(colorScheme == .dark ? 0.94 : 0.98),
                            AppTheme.cardBackground.opacity(colorScheme == .dark ? 0.82 : 0.90)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [AppTheme.glassStrokeStrong, AppTheme.glassStrokeSoft],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(
            color: AppTheme.glassShadow.opacity(colorScheme == .dark ? 0.82 : 0.60),
            radius: colorScheme == .dark ? 10 : 6,
            x: 0,
            y: 3
        )
    }

    @ViewBuilder
    private func premiumBenefitRow(icon: String, text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppTheme.orangeStrong)
                .frame(width: 20)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textPrimary)
        }
    }

    // MARK: Premium active card

    @ViewBuilder
    private var premiumActiveCard: some View {
        switch accountSession {
        case .signedOut:
            premiumSignedOutCard
        case let .signedIn(profile):
            premiumSignedInCard(profile: profile)
        }
    }

    private var premiumSignedOutCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Premium badge
            HStack(spacing: 6) {
                Image(systemName: "crown.fill")
                    .font(.system(size: 11, weight: .semibold))
                Text(I18n.t(locale, "settings_premium_active_badge"))
                    .font(.caption.weight(.semibold))
            }
            .foregroundStyle(AppTheme.orangeStrong)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule(style: .continuous)
                    .fill(AppTheme.orange.opacity(colorScheme == .dark ? 0.22 : 0.12))
            )

            // Headline + body
            VStack(alignment: .leading, spacing: 5) {
                Text(I18n.t(locale, "settings_premium_signed_out_headline"))
                    .font(.headline)
                Text(I18n.t(locale, "settings_account_signed_out_body"))
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Apple Sign In button
            Button {
                onSignInWithApple()
            } label: {
                HStack(spacing: 8) {
                    if isAccountActionInFlight {
                        ProgressView()
                            .tint(colorScheme == .dark ? Color.black : Color.white)
                            .scaleEffect(0.85)
                    } else {
                        Image(systemName: "apple.logo")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    Text(I18n.t(locale, "settings_account_sign_in_apple"))
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(colorScheme == .dark ? Color.white : Color.black)
                )
                .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
            }
            .disabled(isAccountActionInFlight)
            .springyButton(pressScale: 0.97)
            .animation(.easeInOut(duration: 0.2), value: isAccountActionInFlight)

            // Error feedback
            if case let .failed(msg) = cloudSyncState {
                syncStatusRow(state: cloudSyncState, message: msg, showRetry: false)
            }

            Text(I18n.t(locale, "settings_account_local_only_caption"))
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .flatCard()
    }

    private func premiumSignedInCard(profile: AppAccountProfile) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // ── Profile header ────────────────────────────────
            HStack(spacing: 12) {
                // Avatar circle
                ZStack {
                    Circle()
                        .fill(AppTheme.orange.opacity(colorScheme == .dark ? 0.28 : 0.16))
                    Text(profile.primaryLabel.prefix(1).uppercased())
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(AppTheme.orangeStrong)
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 4) {
                    Text(profile.primaryLabel)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    if let secondaryLabel = profile.secondaryLabel {
                        Text(secondaryLabel)
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    }
                    // Premium badge lives under the text — never competes for width
                    HStack(spacing: 4) {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 9, weight: .semibold))
                        Text(I18n.t(locale, "settings_premium_active_badge"))
                            .font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(AppTheme.orangeStrong)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        Capsule(style: .continuous)
                            .fill(AppTheme.orange.opacity(colorScheme == .dark ? 0.22 : 0.12))
                    )
                }
                Spacer(minLength: 0)
            }
            .padding(.bottom, 14)

            Divider().opacity(0.45)

            // ── Sync status ───────────────────────────────────
            syncStatusRow(state: cloudSyncState, message: syncStatusLabel, showRetry: true)
                .padding(.vertical, 12)

            Divider().opacity(0.45)

            // ── Action buttons ────────────────────────────────
            HStack(spacing: 10) {
                Button {
                    onSyncNow()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 12, weight: .semibold))
                        Text(I18n.t(locale, "settings_account_sync_now"))
                            .font(.subheadline.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .foregroundStyle(AppTheme.textPrimary)
                    .liquidPill(cornerRadius: 12)
                }
                .buttonStyle(.plain)
                .disabled(isAccountActionInFlight)
                .opacity(isAccountActionInFlight ? 0.55 : 1)

                Button {
                    onSignOut()
                } label: {
                    Text(I18n.t(locale, "settings_account_sign_out"))
                        .font(.subheadline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .foregroundStyle(AppTheme.textSecondary)
                        .liquidPill(cornerRadius: 12)
                }
                .buttonStyle(.plain)
                .disabled(isAccountActionInFlight)
            }
            .padding(.top, 12)
        }
        .flatCard()
    }

    // MARK: Error state

    private func premiumErrorCard(message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(I18n.t(locale, "settings_account_title"), systemImage: "exclamationmark.icloud")
                .font(.headline)
                .foregroundStyle(AppTheme.orangeStrong)
            Text(message)
                .font(.caption)
                .foregroundStyle(AppTheme.orangeStrong)
            Text(I18n.t(locale, "settings_account_local_only_caption"))
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)

            HStack(spacing: 10) {
                Button(I18n.t(locale, "settings_account_restore_purchase")) {
                    onRestorePremiumPurchases()
                }
                .buttonStyle(.bordered)
                .disabled(isPremiumActionInFlight)
                Button(I18n.t(locale, "settings_account_redeem_code")) {
                    onRedeemOfferCode()
                }
                .buttonStyle(.bordered)
            }
        }
        .flatCard()
    }

    // MARK: Sync status row (shared)

    @ViewBuilder
    private func syncStatusRow(state: CloudSyncState, message: String, showRetry: Bool) -> some View {
        HStack(spacing: 8) {
            syncStatusIcon(state: state)

            Text(message)
                .font(.caption.weight(.medium))
                .foregroundStyle(syncStatusColor(state: state))
                .animation(.easeInOut(duration: 0.3), value: message)

            Spacer(minLength: 0)

            if showRetry, case .failed = state {
                Button(I18n.t(locale, "settings_sync_retry")) {
                    onSyncNow()
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.orangeStrong)
                .disabled(isAccountActionInFlight)
            }
        }
    }

    @ViewBuilder
    private func syncStatusIcon(state: CloudSyncState) -> some View {
        switch state {
        case .syncing:
            ProgressView()
                .tint(AppTheme.textSecondary)
                .scaleEffect(0.75)
                .frame(width: 16, height: 16)
        case .synced:
            Image(systemName: "checkmark.icloud.fill")
                .font(.system(size: 14))
                .foregroundStyle(Color.green.opacity(0.85))
                .transition(.scale.combined(with: .opacity))
        case .failed:
            Image(systemName: "exclamationmark.icloud.fill")
                .font(.system(size: 14))
                .foregroundStyle(AppTheme.orangeStrong)
        case .localOnly:
            Image(systemName: "icloud.slash")
                .font(.system(size: 14))
                .foregroundStyle(AppTheme.textSecondary)
        }
    }

    private func syncStatusColor(state: CloudSyncState) -> Color {
        switch state {
        case .failed: return AppTheme.orangeStrong
        case .synced: return Color.green.opacity(0.85)
        default: return AppTheme.textSecondary
        }
    }

    private var syncStatusLabel: String {
        switch cloudSyncState {
        case .syncing:
            return I18n.t(locale, "settings_account_sync_now") + "…"
        case .failed:
            return I18n.t(locale, "settings_sync_failed_label")
        case .localOnly:
            return I18n.t(locale, "settings_account_local_only_caption")
        case .synced:
            return lastSyncedLabel
        }
    }

    private var lastSyncedLabel: String {
        let ts = settings.lastCloudSyncAtMs
        guard ts > 0 else { return I18n.t(locale, "settings_sync_not_yet") }
        let elapsed = Int64(Date().timeIntervalSince1970 * 1000) - ts
        let minutes = elapsed / 60_000
        let hours = elapsed / 3_600_000
        if elapsed < 60_000 {
            return I18n.t(locale, "settings_sync_backed_up_now")
        } else if minutes < 60 {
            return I18n.t(locale, "settings_sync_backed_up_mins", ["mins": minutes])
        } else if hours < 24 {
            return I18n.t(locale, "settings_sync_backed_up_hours", ["hours": hours])
        } else {
            return I18n.t(locale, "settings_sync_backed_up_today")
        }
    }

    private var dashboardLayoutCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(I18n.t(locale, "settings_dashboard_layout"))
                .font(.headline)

            inlinePickerRow(
                title: I18n.t(locale, "settings_recent_knots_count"),
                value: String(settings.recentKnotsVisibleCount)
            ) {
                ForEach([1, 2, 3, 4, 5], id: \.self) { count in
                    Button(String(count)) { onSaveRecentKnotsLimit(count) }
                }
            }

            cardDivider

            inlinePickerRow(
                title: I18n.t(locale, "settings_all_knots_count"),
                value: String(settings.allKnotsCollapsedCount)
            ) {
                ForEach([5, 10, 15, 20, 30], id: \.self) { count in
                    Button(String(count)) { onSaveAllKnotsCollapsedLimit(count) }
                }
            }

            cardDivider

            toggleRow(
                title: I18n.t(locale, "settings_recent_preview"),
                subtitle: I18n.t(locale, "settings_recent_preview_desc"),
                isOn: Binding(get: { settings.showRecentPreview }, set: onToggleRecentPreview)
            )

            cardDivider

            toggleRow(
                title: I18n.t(locale, "settings_story_card"),
                subtitle: storyCardSubtitle,
                isOn: Binding(get: { settings.showStoryCard }, set: onToggleStoryCard)
            )
        }
        .flatCard()
    }

    // MARK: – Card 5: Data (export + reset combined)

    private var dataCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(I18n.t(locale, "settings_section_data"))
                .font(.headline)

            Text(I18n.t(locale, "settings_export_body"))
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)

            HStack(spacing: 8) {
                exportFormatButton(
                    title: "JSON",
                    systemImage: "doc.text",
                    format: .json
                )
                exportFormatButton(
                    title: "PDF",
                    systemImage: "doc.richtext",
                    format: .pdf
                )
            }

            if knotCount == 0 && favoriteEchoCount == 0 {
                Text(I18n.t(locale, "settings_export_empty"))
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            cardDivider

            // Reset – destructive, placed at the bottom
            Button {
                showResetDialog = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "trash")
                        .font(.system(size: 13, weight: .semibold))
                    Text(I18n.t(locale, "settings_reset_button"))
                        .font(.subheadline.weight(.semibold))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .foregroundStyle(.red)
                .liquidPill(cornerRadius: 12)
            }
            .buttonStyle(.plain)
        }
        .flatCard()
    }

    // MARK: – Card 6: About & Privacy

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(I18n.t(locale, "settings_section_about"))
                .font(.headline)

            // Replay walkthrough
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

            cardDivider

            // Privacy summary
            Text(privacySummaryText)
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)

            VStack(alignment: .leading, spacing: 5) {
                privacyBullet(I18n.t(locale, "settings_data_privacy_point_local"))
                privacyBullet(I18n.t(locale, "settings_data_privacy_point_ai"))
                privacyBullet(I18n.t(locale, "settings_data_privacy_point_export"))
                privacyBullet(cloudPrivacyBullet)
            }
        }
        .flatCard()
    }

    // MARK: – Optional cards

    private var reliabilityCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(I18n.t(locale, "settings_reliability_title"))
                    .font(.headline)
                Spacer()
                Button {
                    onDismissReliabilityNote()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(8)
                        .liquidPill(cornerRadius: 8)
                }
                .buttonStyle(.plain)
            }
            Text(I18n.t(locale, "settings_reliability_body"))
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .flatCard()
    }

    private var storyCard: some View {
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

    // MARK: – Reusable row components

    /// A thin divider used between rows inside a grouped card
    private var cardDivider: some View {
        Divider()
            .opacity(0.45)
    }

    /// Small header label above a grouped section (caption2, uppercase, secondary colour)
    @ViewBuilder
    private func cardSectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.caption2.weight(.semibold))
            .foregroundStyle(AppTheme.textSecondary)
            .padding(.bottom, 6)
    }

    /// Compact picker row – no outer card, sits inside a grouped flatCard
    @ViewBuilder
    private func inlinePickerRow<MenuContent: View>(
        title: String,
        value: String,
        @ViewBuilder menu: () -> MenuContent
    ) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.subheadline.weight(.medium))
            Spacer()
            Menu {
                menu()
            } label: {
                pickerChip(value)
            }
            .foregroundStyle(AppTheme.textPrimary)
        }
        .padding(.vertical, 4)
    }

    /// Chevron pill label used by all picker menus
    @ViewBuilder
    private func pickerChip(_ label: String) -> some View {
        HStack(spacing: 5) {
            Text(label)
                .font(.footnote)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.semibold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .liquidPill(cornerRadius: 10)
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
    }

    @ViewBuilder
    private func exportFormatButton(title: String, systemImage: String, format: AppController.ExportFormat) -> some View {
        Button {
            exportKnots(format)
        } label: {
            HStack(spacing: 7) {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .semibold))
                Text(title)
                    .font(.subheadline.weight(.semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .foregroundStyle(AppTheme.textPrimary)
            .liquidPill(cornerRadius: 12)
        }
        .buttonStyle(.plain)
        .disabled(knotCount == 0 && favoriteEchoCount == 0)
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

    // MARK: – Labels & helpers

    private var learningLanguageTitle: String {
        switch locale {
        case .en:   return "Learning language"
        case .zhCN: return "学习语言"
        case .zhTW: return "學習語言"
        }
    }

    private var storyCardSubtitle: String {
        switch locale {
        case .en:   return "Show the story card in this page."
        case .zhCN: return "在本页显示故事卡片。"
        case .zhTW: return "在本頁顯示故事卡片。"
        }
    }

    private var privacySummaryText: String {
        switch premiumAccessState {
        case .premium:
            return I18n.t(locale, "settings_data_privacy_body_premium")
        case .checking, .unavailable, .freeTier, .error:
            return I18n.t(locale, "settings_data_privacy_body_free")
        }
    }

    private var cloudPrivacyBullet: String {
        switch premiumAccessState {
        case .premium:
            return I18n.t(locale, "settings_data_privacy_point_cloud_premium")
        case .checking, .unavailable, .freeTier, .error:
            return I18n.t(locale, "settings_data_privacy_point_cloud_free")
        }
    }

    private func appLanguageLabel(_ language: AppLanguagePreference) -> String {
        switch language {
        case .system: return I18n.t(locale, "lang_system")
        case .en:     return I18n.t(locale, "lang_english")
        case .zhCN:   return I18n.t(locale, "lang_zh_cn")
        case .zhTW:   return I18n.t(locale, "lang_zh_tw")
        }
    }

    private func fontScaleLabel(_ scale: AppFontScale) -> String {
        switch scale {
        case .standard: return I18n.t(locale, "settings_font_scale_standard")
        case .large:    return I18n.t(locale, "settings_font_scale_large")
        case .largest:  return I18n.t(locale, "settings_font_scale_largest")
        }
    }

    private func themeModeLabel(_ mode: AppThemeMode) -> String {
        switch mode {
        case .system: return I18n.t(locale, "theme_system")
        case .light:  return I18n.t(locale, "theme_light")
        case .dark:   return I18n.t(locale, "theme_dark")
        }
    }

    private func proficiencyLevelLabel(_ level: AppProficiencyLevel) -> String {
        switch level {
        case .beginnerA2:        return I18n.t(locale, "settings_proficiency_beginner_a2")
        case .intermediateB1B2:  return I18n.t(locale, "settings_proficiency_intermediate_b1b2")
        case .advancedC1:        return I18n.t(locale, "settings_proficiency_advanced_c1")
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

    private func handleLabSecretTap() {
        labTapCount += 1
        labTapResetTask?.cancel()
        if labTapCount >= 7 {
            labTapCount = 0
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            onOpenEchoLab()
            return
        }
        labTapResetTask = Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run { labTapCount = 0 }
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
