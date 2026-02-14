import SwiftUI

struct RootContainerView: View {
    @ObservedObject var controller: AppController

    var body: some View {
        ZStack {
            background

            currentScreenView
                .ignoresSafeArea(.keyboard, edges: .bottom)

            VStack {
                Spacer()
                AppNavigationBar(screen: $controller.currentScreen, locale: controller.locale)
            }
            .ignoresSafeArea(edges: .bottom)

            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Button {
                        controller.setScreen(.add)
                    } label: {
                        Circle()
                            .fill(AppTheme.orange)
                            .frame(width: 56, height: 56)
                            .overlay {
                                Image(systemName: "plus")
                                    .font(.system(size: 24, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 18)
                    .padding(.bottom, 72)
                }
            }
            .ignoresSafeArea(edges: .bottom)

            if controller.showWalkthrough {
                WalkthroughOverlayView(
                    locale: controller.locale,
                    currentTargetLanguage: controller.settings.targetLanguage,
                    onSetTargetLanguage: { language in
                        controller.updateSettings { $0.targetLanguage = language }
                    },
                    onClose: controller.closeWalkthrough,
                    onNavigate: controller.setScreen
                )
                .transition(.opacity)
            }
        }
        .font(.system(.body, design: .rounded))
        .foregroundStyle(AppTheme.textPrimary)
        .animation(.easeInOut(duration: 0.2), value: controller.showWalkthrough)
    }

    @ViewBuilder
    private var currentScreenView: some View {
        switch controller.currentScreen {
        case .dashboard:
            DashboardView(
                vocab: controller.vocab,
                showRecentPreview: controller.settings.showRecentPreview,
                locale: controller.locale,
                onDelete: controller.deleteWord
            )
        case .add:
            AddWordView(
                aiQuotaExceeded: controller.settings.aiQuotaExceeded,
                targetLanguage: controller.settings.targetLanguage,
                locale: controller.locale,
                onAdd: { draft in
                    controller.addWord(draft)
                    controller.setScreen(.dashboard)
                },
                onQuotaExceeded: controller.markAIQuotaExceeded,
                onBack: { controller.setScreen(.dashboard) }
            )
        case .echo:
            EchoView(
                vocab: controller.vocab,
                aiQuotaExceeded: controller.settings.aiQuotaExceeded,
                targetLanguage: controller.settings.targetLanguage,
                locale: controller.locale,
                onQuotaExceeded: controller.markAIQuotaExceeded
            )
        case .settings:
            SettingsView(
                settings: controller.settings,
                locale: controller.locale,
                showStoryCard: controller.settings.showStoryCard,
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
                onSaveAppLanguage: { lang in
                    controller.updateSettings { $0.appLanguage = lang }
                }
            )
        }
    }

    private var background: some View {
        AppTheme.pageBackground
            .ignoresSafeArea()
    }
}
