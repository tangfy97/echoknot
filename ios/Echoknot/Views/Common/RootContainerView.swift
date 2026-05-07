import SwiftUI
import UIKit

struct RootContainerView: View {
    @Bindable var controller: AppController
    @State private var addOriginScreen: AppController.Screen = .dashboard
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var isRegularWidth: Bool { horizontalSizeClass == .regular }

    var body: some View {
        ZStack {
            background

            // Tab screens: all kept alive in a ZStack, shown/hidden via opacity.
            // This avoids destroying and re-creating views on every tab tap, which
            // was causing 1+ second lags because KnotDictionaryView runs O(n log n)
            // sorts synchronously in its body on every new instantiation.
            HStack {
                Spacer(minLength: 0)
                tabScreensContainer
                    .frame(maxWidth: isRegularWidth ? 680 : .infinity)
                Spacer(minLength: 0)
            }
            .safeAreaPadding(.top, 4)
            .ignoresSafeArea(.keyboard, edges: .bottom)

            // Add screen: full-screen overlay, created fresh each time.
            if controller.currentScreen == .add {
                AddWordView(
                    aiQuotaExceeded: controller.settings.aiQuotaExceeded,
                    autoFillCallsRemaining: controller.remainingDailyAutoFills,
                    targetLanguage: controller.settings.targetLanguage,
                    proficiencyLevel: controller.settings.proficiencyLevel,
                    locale: controller.locale,
                    onAdd: { draft in
                        controller.addWord(draft)
                        controller.setScreen(resolveAddDismissScreen())
                    },
                    onQuotaExceeded: controller.markAIQuotaExceeded,
                    onConsumeAutoFillCredit: controller.consumeAutoFillCredit,
                    onBack: {
                        controller.setScreen(resolveAddDismissScreen())
                    }
                )
                .frame(maxWidth: isRegularWidth ? 680 : .infinity)
                .safeAreaPadding(.top, 4)
                .ignoresSafeArea(.keyboard, edges: .bottom)
                .transition(.opacity)
                .animation(.easeInOut(duration: 0.12), value: controller.currentScreen)
            }

            if shouldShowFloatingAddButton {
                floatingAddButton
            }

            if controller.showWalkthrough {
                WalkthroughOverlayView(
                    locale: controller.locale,
                    currentTargetLanguage: controller.settings.targetLanguage,
                    currentProficiencyLevel: controller.settings.proficiencyLevel,
                    onSetTargetLanguage: { language in
                        controller.updateSettings { $0.targetLanguage = language }
                    },
                    onSetProficiencyLevel: { level in
                        controller.updateSettings { $0.proficiencyLevel = level }
                    },
                    onClose: controller.closeWalkthrough,
                    onNavigate: controller.setScreen
                )
                .transition(.opacity)
            }
        }
        .font(.system(.body, design: .rounded))
        .preferredColorScheme(controller.settings.themeMode.preferredColorScheme)
        .dynamicTypeSize(controller.settings.fontScale.dynamicTypeSize)
        .foregroundStyle(AppTheme.textPrimary)
        .animation(.easeInOut(duration: 0.2), value: controller.showWalkthrough)
        .safeAreaInset(edge: .bottom, spacing: 6) {
            if shouldShowNavigationBar {
                AppNavigationBar(screen: $controller.currentScreen, locale: controller.locale)
            }
        }
        .task {
            controller.start()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            controller.refreshDailyAIQuotaIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            controller.refreshDailyAIQuotaIfNeeded()
        }
    }

    // MARK: – Tab screens (keep-alive ZStack)

    private var tabScreensContainer: some View {
        let isAdd = controller.currentScreen == .add
        return ZStack {
            DashboardView(
                vocab: controller.vocab,
                locale: controller.locale,
                streakCount: controller.settings.streakCount,
                hasStreakToday: controller.hasStreakToday,
                dailyQuote: controller.dailyQuote,
                isDailyQuoteLoading: controller.isDailyQuoteLoading,
                onDelete: controller.deleteWord,
                onEdit: { id, draft in controller.editWord(id, updatedDraft: draft) },
                onRefreshDetails: controller.refreshWordDetails
            )
            .opacity(controller.currentScreen == .dashboard ? 1 : 0)
            .allowsHitTesting(controller.currentScreen == .dashboard)
            .accessibilityHidden(controller.currentScreen != .dashboard)

            KnotDictionaryView(
                vocab: controller.vocab,
                locale: controller.locale,
                onDelete: controller.deleteWord,
                preferredLanguage: controller.settings.targetLanguage,
                onNormalizeWords: controller.normalizeWordBookCapitalization,
                onRefreshWordBook: controller.refreshWordBook,
                onAdd: openAdd,
                onEdit: { id, draft in controller.editWord(id, updatedDraft: draft) },
                onRefreshDetails: controller.refreshWordDetails
            )
            .opacity(controller.currentScreen == .dictionary ? 1 : 0)
            .allowsHitTesting(controller.currentScreen == .dictionary)
            .accessibilityHidden(controller.currentScreen != .dictionary)

            EchoView(
                vocab: controller.vocab,
                aiQuotaExceeded: controller.settings.aiQuotaExceeded,
                echoCallsRemaining: controller.remainingDailyEchos,
                targetLanguage: controller.settings.targetLanguage,
                proficiencyLevel: controller.settings.proficiencyLevel,
                echoSentenceLimit: controller.settings.echoSentenceLimit,
                recentEchos: controller.recentEchos,
                favoriteEchos: controller.favoriteEchos,
                locale: controller.locale,
                onQuotaExceeded: controller.markAIQuotaExceeded,
                onConsumeEchoCredit: controller.consumeEchoCredit,
                onSaveGeneratedEcho: controller.saveGeneratedEcho,
                onToggleFavoriteEcho: controller.toggleFavoriteEcho,
                onDeleteEcho: controller.deleteEcho,
                onDeleteAllEchos: controller.deleteAllEchos,
                initialEcho: controller.recentEchos.first(where: { $0.language == controller.settings.targetLanguage }) ?? controller.recentEchos.first
            )
            .opacity(controller.currentScreen == .echo ? 1 : 0)
            .allowsHitTesting(controller.currentScreen == .echo)
            .accessibilityHidden(controller.currentScreen != .echo)

            SettingsView(
                settings: controller.settings,
                accountSession: controller.accountSession,
                cloudSyncState: controller.cloudSyncState,
                isAccountActionInFlight: controller.isAccountActionInFlight,
                premiumAccessState: controller.premiumAccessState,
                isPremiumActionInFlight: controller.isPremiumActionInFlight,
                locale: controller.locale,
                knotCount: controller.vocab.count,
                favoriteEchoCount: controller.favoriteEchos.count,
                dailyAutoFillsUsed: controller.settings.dailyAutoFillCount,
                dailyAutoFillLimit: AppSettings.dailyAutoFillLimit,
                dailyEchosUsed: controller.settings.dailyEchoCount,
                dailyEchoLimit: AppSettings.dailyEchoLimit,
                onSaveLanguage: { lang in controller.updateSettings { $0.targetLanguage = lang } },
                onToggleRecentPreview: { next in controller.updateSettings { $0.showRecentPreview = next } },
                onReplayWalkthrough: controller.replayWalkthrough,
                onSaveAppLanguage: { lang in controller.updateSettings { $0.appLanguage = lang } },
                onSaveThemeMode: { mode in controller.updateSettings { $0.themeMode = mode } },
                onSaveFontScale: { scale in controller.updateSettings { $0.fontScale = scale } },
                onSaveProficiencyLevel: { level in controller.updateSettings { $0.proficiencyLevel = level } },
                onSaveEchoSentenceLimit: { count in controller.updateSettings { $0.echoSentenceLimit = count } },
                onSaveRecentKnotsLimit: { count in controller.updateSettings { $0.recentKnotsVisibleCount = count } },
                onSaveAllKnotsCollapsedLimit: { count in controller.updateSettings { $0.allKnotsCollapsedCount = count } },
                onExportKnots: { format in controller.exportKnots(format: format) },
                onResetAllData: controller.resetAllData,
                onSignInWithApple: controller.signInWithApple,
                onSignOut: controller.signOut,
                onSyncNow: controller.syncNow,
                onPurchasePremium: controller.purchasePremium,
                onRestorePremiumPurchases: controller.restorePremiumPurchases,
                onRedeemOfferCode: controller.redeemPremiumOfferCode,
                onRedeemInviteCode: controller.redeemPremiumInviteCode,
                onAcceptLegalTerms: { controller.updateSettings { $0.hasAcceptedLegalTerms = true } },
                premiumHasInviteCodePath: controller.premiumHasInviteCodePath
            )
            .opacity(controller.currentScreen == .settings ? 1 : 0)
            .allowsHitTesting(controller.currentScreen == .settings)
            .accessibilityHidden(controller.currentScreen != .settings)
        }
        // Dim all tabs while Add screen is active so content behind is less distracting
        .opacity(isAdd ? 0 : 1)
    }

    private var floatingAddButton: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                Button {
                    openAdd()
                } label: {
                    ZStack {
                        // Glass base layer
                        Capsule(style: .continuous)
                            .fill(.ultraThinMaterial)
                            .frame(width: 58, height: 58)

                        // Orange tinted fill
                        Capsule(style: .continuous)
                            .fill(AppTheme.orange.opacity(0.82))
                            .frame(width: 58, height: 58)

                        // Highlight shimmer at top
                        Capsule(style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.28), Color.white.opacity(0.0)],
                                    startPoint: .top,
                                    endPoint: .center
                                )
                            )
                            .frame(width: 58, height: 58)

                        Image(systemName: "plus")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(AppTheme.onAccent)
                    }
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(AppTheme.glassStrokeStrong, lineWidth: 1)
                    )
                    .shadow(
                        color: AppTheme.orange.opacity(0.40),
                        radius: 12, x: 0, y: 4
                    )
                }
                .buttonStyle(SpringyButtonStyle(pressScale: 0.88))
                .accessibilityLabel(I18n.t(controller.locale, "add_title"))
                .padding(.trailing, floatingAddButtonTrailingPadding)
                .padding(.bottom, floatingAddButtonBottomPadding)
            }
        }
    }

    private var shouldShowFloatingAddButton: Bool {
        !controller.showWalkthrough && controller.currentScreen == .dashboard
    }

    private var shouldShowNavigationBar: Bool {
        controller.currentScreen != .add
    }

    private var floatingAddButtonTrailingPadding: CGFloat { isRegularWidth ? 32 : 18 }
    private var floatingAddButtonBottomPadding: CGFloat { isRegularWidth ? 28 : 28 }

    private func openAdd() {
        addOriginScreen = controller.currentScreen
        controller.setScreen(.add)
    }

    private func resolveAddDismissScreen() -> AppController.Screen {
        addOriginScreen == .add ? .dashboard : addOriginScreen
    }

    private var background: some View {
        ZStack {
            LinearGradient(
                colors: [AppTheme.pageTop, AppTheme.pageBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [AppTheme.glowPrimary, AppTheme.glowPrimary.opacity(0)],
                center: .center,
                startRadius: 24,
                endRadius: 170
            )
            .frame(width: 340, height: 340)
            .offset(x: -130, y: -240)

        }
    }
}
