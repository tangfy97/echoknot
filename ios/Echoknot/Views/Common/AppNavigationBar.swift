import SwiftUI

struct AppNavigationBar: View {
    private struct NavItem: Identifiable {
        let id: AppController.Screen
        let icon: String
        let title: String
    }

    @Binding var screen: AppController.Screen
    let locale: AppLocale
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var impactGenerator = UIImpactFeedbackGenerator(style: .light)

    private var isRegularWidth: Bool { horizontalSizeClass == .regular }

    private var items: [NavItem] {
        [
            NavItem(id: .dashboard, icon: "house", title: I18n.t(locale, "nav_home")),
            NavItem(id: .dictionary, icon: "books.vertical", title: I18n.t(locale, "nav_knots")),
            NavItem(id: .echo, icon: "sparkles", title: I18n.t(locale, "nav_echo")),
            NavItem(id: .settings, icon: "gearshape", title: I18n.t(locale, "nav_settings"))
        ]
    }

    var body: some View {
        HStack {
            Spacer(minLength: 0)
            HStack(spacing: 2) {
                ForEach(items) { item in
                    navButton(item)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .background(
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                AppTheme.pageBackground.opacity(colorScheme == .dark ? 0.96 : 0.98),
                                AppTheme.pageBackground.opacity(colorScheme == .dark ? 0.92 : 0.96)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(
                        colorScheme == .dark
                            ? AppTheme.glassStrokeSoft
                            : AppTheme.glassStrokeStrong,
                        lineWidth: 1
                    )
                    .allowsHitTesting(false)
            )
            .shadow(
                color: AppTheme.glassShadow.opacity(colorScheme == .dark ? 0.40 : 0.35),
                radius: 10, x: 0, y: 3
            )
            Spacer(minLength: 0)
        }
        .frame(maxWidth: isRegularWidth ? 560 : .infinity)
        .padding(.horizontal, isRegularWidth ? 0 : 24)
        .padding(.top, 2)
        .padding(.bottom, 4)
        .onAppear { impactGenerator.prepare() }
    }

    @ViewBuilder
    private func navButton(_ item: NavItem) -> some View {
        let isActive = screen == item.id
        Button {
            guard screen != item.id else { return }
            impactGenerator.impactOccurred()
            impactGenerator.prepare()
            screen = item.id
        } label: {
            HStack(spacing: 6) {
                Image(systemName: item.icon)
                    .font(.system(size: 17, weight: isActive ? .semibold : .regular))

                if isActive {
                    Text(item.title)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .allowsTightening(true)
                        .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .leading)))
                }
            }
            .foregroundStyle(
                isActive
                    ? AppTheme.orangeStrong
                    : AppTheme.textSecondary.opacity(0.70)
            )
            .padding(.horizontal, isActive ? 14 : 0)
            .padding(.vertical, 9)
            // Fixed width for inactive (icon-only) — prevents any capsule fill from becoming circular
            .frame(width: isActive ? nil : 48, alignment: .center)
            .background(
                Capsule(style: .continuous)
                    // Orange-tinted background only for active; inactive has no fill → no dark-mode circle
                    .fill(
                        isActive
                            ? AppTheme.orange.opacity(colorScheme == .dark ? 0.22 : 0.12)
                            : Color.clear
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.title)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}
