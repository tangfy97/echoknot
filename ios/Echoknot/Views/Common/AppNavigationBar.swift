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
            NavItem(id: .dashboard, icon: "books.vertical", title: I18n.t(locale, "nav_knots")),
            NavItem(id: .echo,      icon: "sparkles",  title: I18n.t(locale, "nav_echo")),
            NavItem(id: .settings,  icon: "gearshape", title: I18n.t(locale, "nav_settings"))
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
                color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.09),
                radius: 14, x: 0, y: 5
            )
            .animation(.spring(response: 0.30, dampingFraction: 0.80), value: screen)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .padding(.top, 2)
        .padding(.bottom, 4)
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
    }
}
