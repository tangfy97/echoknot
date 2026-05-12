import SwiftUI

struct AppNavigationBar: View {
    private struct NavItem: Identifiable {
        let id: String
        let screen: AppController.Screen?
        let icon: String
        let selectedIcon: String
        let title: String
        let isCaptureAction: Bool
    }

    @Binding var screen: AppController.Screen
    let locale: AppLocale
    let onOpenAdd: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var impactGenerator = UIImpactFeedbackGenerator(style: .light)

    private var isRegularWidth: Bool { horizontalSizeClass == .regular }
    private var islandCornerRadius: CGFloat { 32 }
    private var selectedCornerRadius: CGFloat { 24 }
    private var navAccent: Color { AppTheme.posColor(for: .noun) }
    private var islandGlassTint: Color {
        Color.white.opacity(colorScheme == .dark ? 0.010 : 0.018)
    }

    private var items: [NavItem] {
        [
            NavItem(id: "home", screen: .dashboard, icon: "house", selectedIcon: "house.fill", title: I18n.t(locale, "nav_home"), isCaptureAction: false),
            NavItem(id: "words", screen: .dictionary, icon: "character.book.closed", selectedIcon: "character.book.closed.fill", title: I18n.t(locale, "nav_knots"), isCaptureAction: false),
            NavItem(id: "capture", screen: nil, icon: "plus", selectedIcon: "plus", title: I18n.t(locale, "nav_capture"), isCaptureAction: true),
            NavItem(id: "echo", screen: .echo, icon: "quote.bubble", selectedIcon: "quote.bubble.fill", title: I18n.t(locale, "nav_echo"), isCaptureAction: false),
            NavItem(id: "settings", screen: .settings, icon: "slider.horizontal.3", selectedIcon: "slider.horizontal.3", title: I18n.t(locale, "nav_settings"), isCaptureAction: false)
        ]
    }

    var body: some View {
        HStack {
            Spacer(minLength: 0)
            navigationIsland
            Spacer(minLength: 0)
        }
        .frame(maxWidth: isRegularWidth ? 398 : 374)
        .padding(.horizontal, isRegularWidth ? 0 : 10)
        .padding(.bottom, isRegularWidth ? 6 : 0)
        .onAppear { impactGenerator.prepare() }
    }

    @ViewBuilder
    private var navigationIsland: some View {
        if #available(iOS 26.0, *), !reduceTransparency {
            navItemsRow
                .padding(5)
                .background { translucentIslandBase }
                .overlay(islandTintOverlay)
                .clipShape(RoundedRectangle(cornerRadius: islandCornerRadius, style: .continuous))
                .glassEffect(
                    .regular.tint(islandGlassTint),
                    in: .rect(cornerRadius: islandCornerRadius)
                )
                .overlay(islandStroke)
                .shadow(color: AppTheme.glassShadow.opacity(colorScheme == .dark ? 0.25 : 0.13), radius: 18, x: 0, y: 8)
        } else {
            navItemsRow
                .padding(5)
                .background { translucentIslandBase }
                .overlay(islandTintOverlay)
                .clipShape(RoundedRectangle(cornerRadius: islandCornerRadius, style: .continuous))
                .overlay(islandStroke)
                .shadow(color: AppTheme.glassShadow.opacity(colorScheme == .dark ? 0.30 : 0.15), radius: 18, x: 0, y: 8)
        }
    }

    private var navItemsRow: some View {
        HStack(spacing: 3) {
            ForEach(items) { item in
                navButton(item)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var islandStroke: some View {
        RoundedRectangle(cornerRadius: islandCornerRadius, style: .continuous)
            .stroke(
                LinearGradient(
                    colors: [
                        Color.white.opacity(colorScheme == .dark ? 0.20 : 0.62),
                        AppTheme.glassStrokeSoft.opacity(colorScheme == .dark ? 0.14 : 0.30)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1
            )
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private var translucentIslandBase: some View {
        if reduceTransparency {
            RoundedRectangle(cornerRadius: islandCornerRadius, style: .continuous)
                .fill(AppTheme.pageBackground.opacity(0.88))
        } else if #available(iOS 26.0, *) {
            RoundedRectangle(cornerRadius: islandCornerRadius, style: .continuous)
                .fill(Color.white.opacity(colorScheme == .dark ? 0.020 : 0.045))
        } else {
            RoundedRectangle(cornerRadius: islandCornerRadius, style: .continuous)
                .fill(.ultraThinMaterial)
        }
    }

    private var islandTintOverlay: some View {
        RoundedRectangle(cornerRadius: islandCornerRadius, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(colorScheme == .dark ? 0.035 : 0.115),
                        Color.white.opacity(colorScheme == .dark ? 0.006 : 0.018)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .blendMode(.plusLighter)
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private func navButton(_ item: NavItem) -> some View {
        let isActive = item.screen == screen
        Button {
            impactGenerator.impactOccurred()
            impactGenerator.prepare()
            if item.isCaptureAction {
                onOpenAdd()
            } else if let nextScreen = item.screen, screen != nextScreen {
                screen = nextScreen
            }
        } label: {
            VStack(spacing: 2) {
                navIcon(item, isActive: isActive)

                Text(item.title)
                    .font(.system(size: 9.5, weight: isActive ? .semibold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
                    .allowsTightening(true)
                    .frame(maxWidth: .infinity)
            }
            .foregroundStyle(navForeground(isActive: isActive, isCaptureAction: item.isCaptureAction))
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .center)
            .background { selectedLens(isActive: isActive) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(item.title)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    @ViewBuilder
    private func navIcon(_ item: NavItem, isActive: Bool) -> some View {
        if item.isCaptureAction {
            ZStack {
                Circle()
                    .fill(navAccent.opacity(colorScheme == .dark ? 0.18 : 0.12))
                    .frame(width: 25, height: 25)
                Image(systemName: item.icon)
                    .font(.system(size: 14, weight: .bold))
                    .symbolRenderingMode(.hierarchical)
            }
            .frame(height: 25)
        } else {
            Image(systemName: isActive ? item.selectedIcon : item.icon)
                .font(.system(size: 17, weight: isActive ? .semibold : .medium))
                .symbolRenderingMode(.hierarchical)
                .frame(height: 25)
        }
    }

    private func navForeground(isActive: Bool, isCaptureAction: Bool) -> Color {
        if isCaptureAction {
            return navAccent
        }
        if isActive {
            return navAccent
        }
        return AppTheme.textSecondary.opacity(colorScheme == .dark ? 0.76 : 0.70)
    }

    @ViewBuilder
    private func selectedLens(isActive: Bool) -> some View {
        if isActive {
            selectedTelegramLens
        }
    }

    private var selectedTelegramLens: some View {
        selectedLensFill
            .overlay(
                RoundedRectangle(cornerRadius: selectedCornerRadius, style: .continuous)
                    .fill(navAccent.opacity(colorScheme == .dark ? 0.050 : 0.035))
            )
            .overlay(
                RoundedRectangle(cornerRadius: selectedCornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(colorScheme == .dark ? 0.15 : 0.48),
                                Color.white.opacity(colorScheme == .dark ? 0.035 : 0.12)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
            )
            .shadow(color: AppTheme.glassShadow.opacity(colorScheme == .dark ? 0.14 : 0.075), radius: 8, x: 0, y: 3)
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private var selectedLensFill: some View {
        if reduceTransparency {
            RoundedRectangle(cornerRadius: selectedCornerRadius, style: .continuous)
                .fill(navAccent.opacity(0.12))
        } else {
            RoundedRectangle(cornerRadius: selectedCornerRadius, style: .continuous)
                .fill(.thinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: selectedCornerRadius, style: .continuous)
                        .fill(Color.white.opacity(colorScheme == .dark ? 0.020 : 0.105))
                )
        }
    }
}
