import SwiftUI

struct RootContainerView: View {
    @ObservedObject var controller: AppController
    @State private var addOriginScreen: AppController.Screen = .dashboard

    var body: some View {
        ZStack {
            background

            currentScreenView
                .id(controller.currentScreen)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .offset(y: 8)),
                    removal: .opacity
                ))
                .safeAreaPadding(.top, 4)
                .ignoresSafeArea(.keyboard, edges: .bottom)
                .animation(.spring(response: 0.32, dampingFraction: 0.88), value: controller.currentScreen)

            if shouldShowFloatingAddButton {
                floatingAddButton
            }

            if !controller.showWalkthrough {
                floatingThemeButton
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
            AppNavigationBar(screen: $controller.currentScreen, locale: controller.locale)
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
                onDelete: controller.deleteWord,
                onExportKnots: { format in
                    controller.exportKnots(format: format)
                },
                onEdit: { id, draft in
                    controller.editWord(id, updatedDraft: draft)
                }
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
                }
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
                .padding(.trailing, 18)
                .padding(.bottom, 88)
            }
        }
    }

    private var floatingThemeButton: some View {
        VStack {
            HStack {
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.70)) {
                        let current = controller.settings.themeMode
                        let next: AppThemeMode
                        switch current {
                        case .light:  next = .dark
                        case .dark:   next = .system
                        case .system: next = .light
                        }
                        controller.updateSettings { $0.themeMode = next }
                    }
                } label: {
                    Image(systemName: themeButtonIcon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .frame(width: 38, height: 38)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.52), lineWidth: 1))
                        .shadow(color: Color.black.opacity(0.10), radius: 8, x: 0, y: 3)
                        .animation(.spring(response: 0.28, dampingFraction: 0.72), value: controller.settings.themeMode)
                }
                .buttonStyle(SpringyButtonStyle(pressScale: 0.90))
                .accessibilityLabel(themeButtonAccessibilityLabel)
                .padding(.trailing, 16)
            }
            .padding(.top, 4)
            Spacer()
        }
    }

    private var themeButtonIcon: String {
        switch controller.settings.themeMode {
        case .light:  return "sun.max.fill"
        case .dark:   return "moon.fill"
        case .system: return "circle.lefthalf.filled"
        }
    }

    private var themeButtonAccessibilityLabel: String {
        switch controller.settings.themeMode {
        case .light:  return I18n.t(controller.locale, "theme_switch_to_dark")
        case .dark:   return I18n.t(controller.locale, "theme_switch_to_system")
        case .system: return I18n.t(controller.locale, "theme_switch_to_light")
        }
    }

    private var shouldShowFloatingAddButton: Bool {
        !controller.showWalkthrough && (controller.currentScreen == .dashboard || controller.currentScreen == .echo)
    }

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

            Circle()
                .fill(AppTheme.glowPrimary)
                .frame(width: 340, height: 340)
                .blur(radius: 40)
                .offset(x: -130, y: -240)

            Circle()
                .fill(AppTheme.glowAccent)
                .frame(width: 300, height: 300)
                .blur(radius: 36)
                .offset(x: 150, y: 250)
        }
    }
}
