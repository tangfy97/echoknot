import SwiftUI

struct RootContainerView: View {
    @Bindable var controller: AppController
    @State private var addOriginScreen: AppController.Screen = .dashboard
    @State private var fabPulse = false

    var body: some View {
        ZStack {
            background

            currentScreenView
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .offset(y: 8)),
                    removal: .opacity
                ))
                .safeAreaPadding(.top, 4)
                .ignoresSafeArea(.keyboard, edges: controller.currentScreen == .echoLab ? [] : .bottom)
                .animation(.spring(response: 0.32, dampingFraction: 0.88), value: controller.currentScreen)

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
    }

    @ViewBuilder
    private var currentScreenView: some View {
        switch controller.currentScreen {
        case .dashboard:
            DashboardView(
                vocab: controller.vocab,
                showRecentPreview: controller.settings.showRecentPreview,
                recentKnotsLimit: controller.settings.recentKnotsVisibleCount,
                allKnotsCollapsedLimit: controller.settings.allKnotsCollapsedCount,
                locale: controller.locale,
                streakCount: controller.settings.streakCount,
                hasStreakToday: controller.hasStreakToday,
                onDelete: controller.deleteWord,
                onExportKnots: { format in
                    controller.exportKnots(format: format)
                },
                onEdit: { id, draft in
                    controller.editWord(id, updatedDraft: draft)
                },
                onRefreshDetails: controller.refreshWordDetails
            )
        case .dictionary:
            KnotDictionaryView(
                vocab: controller.vocab,
                locale: controller.locale,
                onDelete: controller.deleteWord,
                preferredLanguage: controller.settings.targetLanguage,
                onNormalizeWords: controller.normalizeWordBookCapitalization,
                onRefreshWordBook: controller.refreshWordBook,
                onAdd: openAdd,
                onEdit: { id, draft in
                    controller.editWord(id, updatedDraft: draft)
                },
                onRefreshDetails: controller.refreshWordDetails
            )
        case .add:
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
        case .echo:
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
        case .settings:
            SettingsView(
                settings: controller.settings,
                accountSession: controller.accountSession,
                cloudSyncState: controller.cloudSyncState,
                isAccountActionInFlight: controller.isAccountActionInFlight,
                premiumAccessState: controller.premiumAccessState,
                isPremiumActionInFlight: controller.isPremiumActionInFlight,
                locale: controller.locale,
                showStoryCard: controller.settings.showStoryCard,
                showReliabilityNote: !controller.settings.reliabilityNotesSeen,
                knotCount: controller.vocab.count,
                favoriteEchoCount: controller.favoriteEchos.count,
                dailyAutoFillsUsed: controller.settings.dailyAutoFillCount,
                dailyAutoFillLimit: AppSettings.dailyAutoFillLimit,
                dailyEchosUsed: controller.settings.dailyEchoCount,
                dailyEchoLimit: AppSettings.dailyEchoLimit,
                onSaveLanguage: { lang in
                    controller.updateSettings { $0.targetLanguage = lang }
                },
                onToggleRecentPreview: { next in
                    controller.updateSettings { $0.showRecentPreview = next }
                },
                onToggleStoryCard: { next in
                    controller.updateSettings { $0.showStoryCard = next }
                },
                onReplayWalkthrough: controller.replayWalkthrough,
                onHideStoryCard: {
                    controller.updateSettings { $0.showStoryCard = false }
                },
                onDismissReliabilityNote: {
                    controller.updateSettings { $0.reliabilityNotesSeen = true }
                },
                onSaveAppLanguage: { lang in
                    controller.updateSettings { $0.appLanguage = lang }
                },
                onSaveThemeMode: { mode in
                    controller.updateSettings { $0.themeMode = mode }
                },
                onSaveFontScale: { scale in
                    controller.updateSettings { $0.fontScale = scale }
                },
                onSaveProficiencyLevel: { level in
                    controller.updateSettings { $0.proficiencyLevel = level }
                },
                onSaveEchoSentenceLimit: { count in
                    controller.updateSettings { $0.echoSentenceLimit = count }
                },
                onSaveRecentKnotsLimit: { count in
                    controller.updateSettings { $0.recentKnotsVisibleCount = count }
                },
                onSaveAllKnotsCollapsedLimit: { count in
                    controller.updateSettings { $0.allKnotsCollapsedCount = count }
                },
                onExportKnots: { format in
                    controller.exportKnots(format: format)
                },
                onResetAllData: controller.resetAllData,
                onOpenEchoLab: {
                    controller.setScreen(.echoLab)
                },
                onSignInWithApple: controller.signInWithApple,
                onSignOut: controller.signOut,
                onSyncNow: controller.syncNow,
                onPurchasePremium: controller.purchasePremium,
                onRestorePremiumPurchases: controller.restorePremiumPurchases,
                onRedeemOfferCode: controller.redeemPremiumOfferCode,
                onRedeemInviteCode: controller.redeemPremiumInviteCode,
                premiumHasInviteCodePath: controller.premiumHasInviteCodePath
            )
        case .echoLab:
            EchoLabView(
                locale: controller.locale,
                libraryItems: controller.echoLabLibrary,
                recentRuns: controller.echoLabRuns,
                knotBridge: EchoLabKnotBridge(
                    hasKnot: { lemma in
                        let normalized = lemma.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        guard !normalized.isEmpty else { return false }
                        return controller.vocab.contains {
                            $0.word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == normalized
                        }
                    },
                    addKnot: { _, wordSurface, lemma, translation, sourceContext in
                        let trimmedWord = lemma.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? wordSurface.trimmingCharacters(in: .whitespacesAndNewlines)
                            : lemma.trimmingCharacters(in: .whitespacesAndNewlines)
                        let trimmedTranslation = translation.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmedWord.isEmpty, !trimmedTranslation.isEmpty else { return false }

                        controller.addWord(
                            WordDraft(
                                word: trimmedWord,
                                translation: trimmedTranslation,
                                sampleUsage: sourceContext,
                                sampleUsageTranslation: "",
                                context: sourceContext,
                                language: "Dutch",
                                tags: ["echo-lab"]
                            )
                        )
                        return true
                    }
                ),
                onSaveRun: controller.saveEchoLabRun,
                onSaveSentenceToLibrary: controller.saveEchoLabSentenceToLibrary,
                onDeleteLibraryItem: controller.deleteEchoLabLibraryItem,
                onBack: {
                    controller.setScreen(.settings)
                }
            )
        }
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
                        if controller.vocab.isEmpty {
                            Circle()
                                .fill(AppTheme.orange.opacity(0.22))
                                .frame(width: 76, height: 76)
                                .scaleEffect(fabPulse ? 1.12 : 1.0)
                                .opacity(fabPulse ? 0.0 : 1.0)
                                .animation(
                                    controller.vocab.isEmpty
                                        ? .easeOut(duration: 1.4).repeatForever(autoreverses: false)
                                        : .default,
                                    value: fabPulse
                                )
                        }
                        Circle()
                            .fill(.ultraThinMaterial)
                            .frame(width: 62, height: 62)
                        Circle()
                            .fill(AppTheme.orange)
                            .frame(width: 52, height: 52)
                        Image(systemName: "plus")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.65), lineWidth: 1)
                    )
                    .shadow(color: AppTheme.orange.opacity(0.35), radius: 12, x: 0, y: 5)
                }
                .buttonStyle(SpringyButtonStyle(pressScale: 0.88))
                .accessibilityLabel(I18n.t(controller.locale, "add_title"))
                .padding(.trailing, floatingAddButtonTrailingPadding)
                .padding(.bottom, floatingAddButtonBottomPadding)
                .onAppear {
                    guard controller.vocab.isEmpty else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        fabPulse = true
                    }
                }
                .onChange(of: controller.vocab.isEmpty) { _, isEmpty in
                    fabPulse = isEmpty
                }
            }
        }
    }

    private var shouldShowFloatingAddButton: Bool {
        !controller.showWalkthrough && controller.currentScreen == .dashboard
    }

    private var shouldShowNavigationBar: Bool {
        controller.currentScreen != .echoLab
            && controller.currentScreen != .add
    }

    private let floatingAddButtonTrailingPadding: CGFloat = 18
    private let floatingAddButtonBottomPadding: CGFloat = 88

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

            RadialGradient(
                colors: [AppTheme.glowAccent, AppTheme.glowAccent.opacity(0)],
                center: .center,
                startRadius: 18,
                endRadius: 150
            )
            .frame(width: 300, height: 300)
            .offset(x: 150, y: 250)
        }
    }
}
