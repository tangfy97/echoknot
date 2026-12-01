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
    let knotCount: Int
    let favoriteEchoCount: Int
    let dailyAutoFillsUsed: Int
    let dailyAutoFillLimit: Int
    let dailyEchosUsed: Int
    let dailyEchoLimit: Int
    let onSaveLanguage: (String) -> Void
    let onToggleRecentPreview: (Bool) -> Void
    let onReplayWalkthrough: () -> Void
    let onSaveAppLanguage: (AppLanguagePreference) -> Void
    let onSaveThemeMode: (AppThemeMode) -> Void
    let onSaveFontScale: (AppFontScale) -> Void
    let onSaveProficiencyLevel: (AppProficiencyLevel) -> Void
    let onSaveEchoSentenceLimit: (Int) -> Void
    let onSaveRecentKnotsLimit: (Int) -> Void
    let onSaveAllKnotsCollapsedLimit: (Int) -> Void
    let onExportKnots: (AppController.ExportFormat) -> URL?
    let onResetAllData: () -> Void
    let onSignInWithApple: () -> Void
    let onSignOut: () -> Void
    let onDeleteAccount: () -> Void
    let onSyncNow: () -> Void
    let onPurchasePremium: () -> Void
    let onRestorePremiumPurchases: () -> Void
    let onRedeemOfferCode: () -> Void
    let onRedeemInviteCode: (String) -> Bool
    let onAcceptLegalTerms: () -> Void
    let premiumHasInviteCodePath: Bool

    @Environment(\.colorScheme) private var colorScheme

    @State private var exportShareItem: ExportShareItem?
    @State private var showExportError = false
    @State private var showResetDialog = false
    @State private var showDeleteAccountDialog = false
    @State private var showInviteCodeAlert = false
    @State private var inviteCodeInput = ""
    @State private var showInviteCodeError = false
    @State private var showLegalConsentSheet = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                AppScreenHeader(
                    title: I18n.t(locale, "settings_title"),
                    subtitle: I18n.t(locale, "settings_subtitle")
                )

                // Account / Backup — always first, it's the highest-value action
                accountCard

                // AI daily usage — contextually right after account
                aiUsageCard

                // Learning — core settings
                learningCard

                // Appearance — personalisation
                appearanceCard

                // Data — export and reset
                dataCard

                // About — links, walkthrough, legal
                aboutCard

                AppFooterView(locale: locale)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 16)
            .padding(.top, 20)
            .padding(.bottom, 104)
        }
        .sheet(isPresented: $showLegalConsentSheet) {
            LegalConsentView(
                locale: locale,
                onAgree: {
                    showLegalConsentSheet = false
                    onAcceptLegalTerms()
                    onSignInWithApple()
                },
                onCancel: {
                    showLegalConsentSheet = false
                }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.hidden)
        }
        .sheet(item: $exportShareItem) { item in
            ShareSheet(activityItems: [item.url])
        }
        .confirmationDialog(
            I18n.t(locale, "settings_delete_account_title"),
            isPresented: $showDeleteAccountDialog,
            titleVisibility: .visible
        ) {
            Button(I18n.t(locale, "settings_delete_account"), role: .destructive) {
                onDeleteAccount()
            }
            Button(I18n.t(locale, "modal_close"), role: .cancel) {}
        } message: {
            Text(I18n.t(locale, "settings_delete_account_body"))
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
        VStack(alignment: .leading, spacing: 0) {
            cardSectionHeader(I18n.t(locale, "settings_section_learning"))

            // Language picker
            HStack(spacing: 10) {
                Text(learningLanguageTitle)
                    .font(.subheadline.weight(.medium))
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
            .padding(.vertical, 4)

            cardDivider

            inlinePickerRow(
                title: I18n.t(locale, "settings_proficiency_level"),
                value: proficiencyLevelLabel(settings.proficiencyLevel)
            ) {
                ForEach(AppProficiencyLevel.allCases, id: \.self) { level in
                    Button(proficiencyLevelLabel(level)) { onSaveProficiencyLevel(level) }
                }
            }

            cardDivider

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

            Button {
                onPurchasePremium()
            } label: {
                AppPrimaryActionLabel(
                    systemImage: "crown.fill",
                    title: isPremiumActionInFlight
                        ? I18n.t(locale, "settings_premium_checking")
                        : I18n.t(locale, "settings_account_upgrade_button"),
                    isLoading: isPremiumActionInFlight
                )
                .padding(.vertical, 13)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(AppTheme.orange)
                )
            }
            .disabled(isPremiumActionInFlight)
            .springyButton(pressScale: 0.96)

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
                    .foregroundStyle(AppTheme.onAccent)
                }
                .springyButton(pressScale: 0.97)
            }
        }
        .flatCard()
    }

    // MARK: Free tier upsell card

    private func premiumUpsellCard(productInfo: PremiumProductInfo?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 7) {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.orangeStrong)
                    Text(I18n.t(locale, "settings_premium_title").uppercased())
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.orangeStrong)

                    Spacer(minLength: 8)

                    if let productInfo {
                        Text(productInfo.displayPrice)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(AppTheme.cardBackground.opacity(0.92))
                            )
                    }
                }

                Text(I18n.t(locale, "settings_premium_headline"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(I18n.t(locale, "settings_account_locked_body"))
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 8) {
                premiumUpgradePill(
                    icon: "bolt.fill",
                    title: I18n.t(locale, "settings_premium_word_ai_label"),
                    freeLimit: AppSettings.freeDailyAutoFillLimit,
                    premiumLimit: AppSettings.premiumDailyAutoFillLimit
                )
                premiumUpgradePill(
                    icon: "quote.bubble",
                    title: I18n.t(locale, "settings_premium_echo_ai_label"),
                    freeLimit: AppSettings.freeDailyEchoLimit,
                    premiumLimit: AppSettings.premiumDailyEchoLimit
                )
            }

            premiumSyncLine

            // ── Primary CTA ──────────────────────────────────
            Button {
                onPurchasePremium()
            } label: {
                AppPrimaryActionLabel(
                    systemImage: "crown.fill",
                    title: isPremiumActionInFlight
                        ? I18n.t(locale, "settings_premium_checking")
                        : I18n.t(locale, "settings_account_upgrade_button"),
                    isLoading: isPremiumActionInFlight
                )
                .contentTransition(.identity)
                .padding(.vertical, 11)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(AppTheme.orange)
                )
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
                    .foregroundStyle(AppTheme.onAccent)
                }
                .springyButton(pressScale: 0.97)
                .padding(.top, 6)
            }
        }
        .flatCard()
    }

    @ViewBuilder
    private var premiumSyncLine: some View {
        HStack(alignment: .center, spacing: 8) {
            Image(systemName: "apple.logo")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(AppTheme.orangeStrong)
                .frame(width: 16)
            Text(I18n.t(locale, "settings_premium_benefit_3"))
                .font(.caption.weight(.medium))
                .foregroundStyle(AppTheme.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: "icloud.and.arrow.up.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary.opacity(0.65))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AppTheme.cardBackground.opacity(colorScheme == .dark ? 0.34 : 0.72))
        )
    }

    @ViewBuilder
    private func premiumUpgradePill(icon: String, title: String, freeLimit: Int, premiumLimit: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.caption2.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }
            .foregroundStyle(AppTheme.orangeStrong)

            Text(I18n.t(
                locale,
                "settings_premium_upgrade_delta",
                ["free": freeLimit, "premium": premiumLimit]
            ))
            .font(.caption.weight(.semibold))
            .foregroundStyle(AppTheme.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.78)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AppTheme.orange.opacity(colorScheme == .dark ? 0.18 : 0.10))
        )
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

            // Apple Sign In button — show consent sheet first if not yet accepted
            Button {
                if settings.hasAcceptedLegalTerms {
                    onSignInWithApple()
                } else {
                    showLegalConsentSheet = true
                }
            } label: {
                AppPrimaryActionLabel(
                    systemImage: "apple.logo",
                    title: I18n.t(locale, "settings_account_sign_in_apple"),
                    isLoading: isAccountActionInFlight
                )
                .padding(.vertical, 13)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(AppTheme.orangeStrong)
                )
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

            Button(I18n.t(locale, "settings_delete_account"), role: .destructive) {
                showDeleteAccountDialog = true
            }
            .font(.subheadline)
            .foregroundStyle(AppTheme.destructive)
            .frame(maxWidth: .infinity, minHeight: 44)
            .disabled(isAccountActionInFlight)
            .padding(.top, 4)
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

            Button {
                onPurchasePremium()
            } label: {
                AppPrimaryActionLabel(
                    systemImage: "crown.fill",
                    title: isPremiumActionInFlight
                        ? I18n.t(locale, "settings_premium_checking")
                        : I18n.t(locale, "settings_account_upgrade_button"),
                    isLoading: isPremiumActionInFlight
                )
                .padding(.vertical, 13)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(AppTheme.orange)
                )
            }
            .disabled(isPremiumActionInFlight)
            .springyButton(pressScale: 0.96)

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
                    .foregroundStyle(AppTheme.onAccent)
                }
                .springyButton(pressScale: 0.97)
                .padding(.top, 4)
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
                .foregroundStyle(AppTheme.syncSuccess)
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
        case .synced: return AppTheme.syncSuccess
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
        VStack(alignment: .leading, spacing: 0) {
            cardSectionHeader(I18n.t(locale, "settings_dashboard_layout"))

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
                isOn: Binding(get: { settings.showRecentPreview }, set: onToggleRecentPreview)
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
                .foregroundStyle(AppTheme.destructive)
                .liquidPill(cornerRadius: 12)
            }
            .buttonStyle(.plain)
        }
        .flatCard()
    }

    // MARK: – Card 6: About & Privacy

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            cardSectionHeader(I18n.t(locale, "settings_section_about"))

            Button {
                onReplayWalkthrough()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 14, weight: .semibold))
                    Text(I18n.t(locale, "settings_replay_walkthrough"))
                        .font(.subheadline.weight(.medium))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .foregroundStyle(AppTheme.textPrimary)
                .liquidPill(cornerRadius: 12)
            }
            .buttonStyle(.plain)

            cardDivider.padding(.vertical, 10)

            HStack {
                Link(I18n.t(locale, "settings_terms"),
                     destination: URL(string: "https://tang-spark.no/echoknot-support")!)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
                Text("·")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.35))
                Link(I18n.t(locale, "settings_privacy"),
                     destination: URL(string: "https://tang-spark.no/echoknot-support")!)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer(minLength: 0)
                if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                    Text("v\(version)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppTheme.textSecondary.opacity(0.45))
                }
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
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.semibold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .liquidPill(cornerRadius: 10)
    }

    @ViewBuilder
    private func toggleRow(title: String, subtitle: String? = nil, isOn: Binding<Bool>) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)

                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)

            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(AppTheme.orange)
        }
        .padding(.vertical, 2)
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

    // MARK: – Labels & helpers

    private var learningLanguageTitle: String {
        switch locale {
        case .en:   return "Learning language"
        case .zhCN: return "学习语言"
        case .zhTW: return "學習語言"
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
