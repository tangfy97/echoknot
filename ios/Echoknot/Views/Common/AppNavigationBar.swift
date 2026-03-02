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

    private var items: [NavItem] {
        [
            NavItem(id: .dashboard, icon: "link",      title: I18n.t(locale, "nav_knots")),
            NavItem(id: .echo,      icon: "sparkles",  title: I18n.t(locale, "nav_echo")),
            NavItem(id: .settings,  icon: "gearshape", title: I18n.t(locale, "nav_settings"))
        ]
    }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items) { item in
                navButton(item)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 7)
        .background(.regularMaterial, in: Capsule(style: .continuous))
        .overlay(
            Capsule(style: .continuous)
                .stroke(
                    colorScheme == .dark
                        ? Color.white.opacity(0.12)
                        : Color.white.opacity(0.55),
                    lineWidth: 1
                )
                .allowsHitTesting(false)
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.30 : 0.10),
            radius: 16, x: 0, y: 6
        )
        .padding(.horizontal, 20)
        .padding(.top, 2)
        .padding(.bottom, 4)
        .animation(.spring(response: 0.30, dampingFraction: 0.80), value: screen)
    }

    @ViewBuilder
    private func navButton(_ item: NavItem) -> some View {
        let isActive = screen == item.id
        Button {
            screen = item.id
        } label: {
            HStack(spacing: 6) {
                Image(systemName: item.icon)
                    .font(.system(size: 17, weight: isActive ? .semibold : .regular))

                if isActive {
                    Text(item.title)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .leading)))
                }
            }
            .foregroundStyle(
                isActive
                    ? AppTheme.orangeStrong
                    : AppTheme.textSecondary.opacity(0.70)
            )
            .padding(.horizontal, isActive ? 14 : 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity)
            .background(
                Capsule(style: .continuous)
                    .fill(
                        isActive
                            ? (colorScheme == .dark
                                ? Color.white.opacity(0.14)
                                : Color.white.opacity(0.72))
                            : Color.clear
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
