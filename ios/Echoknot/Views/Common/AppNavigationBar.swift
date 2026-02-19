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
            NavItem(id: .dashboard, icon: "link", title: I18n.t(locale, "nav_knots")),
            NavItem(id: .echo, icon: "sparkles", title: I18n.t(locale, "nav_echo")),
            NavItem(id: .settings, icon: "gearshape", title: I18n.t(locale, "nav_settings"))
        ]
    }

    var body: some View {
        HStack(spacing: 8) {
            ForEach(items) { item in
                navButton(item)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background(.ultraThinMaterial, in: Capsule(style: .continuous))
        .overlay(
            Capsule(style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [AppTheme.glassStrokeStrong, AppTheme.glassStrokeSoft],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: AppTheme.glassShadow, radius: 20, x: 0, y: 8)
        .padding(.horizontal, 22)
        .padding(.top, 2)
        .padding(.bottom, 3)
        .animation(.spring(response: 0.34, dampingFraction: 0.82), value: screen)
    }

    @ViewBuilder
    private func navButton(_ item: NavItem) -> some View {
        let isActive = screen == item.id
        Button {
            screen = item.id
        } label: {
            HStack(spacing: 7) {
                ZStack {
                    Circle()
                        .fill(isActive ? Color.white.opacity(colorScheme == .dark ? 0.24 : 0.48) : Color.clear)
                        .frame(width: 21, height: 21)
                    Image(systemName: item.icon)
                        .font(.system(size: 16, weight: .semibold))
                }

                if isActive {
                    Text(item.title.uppercased())
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .tracking(0.6)
                        .lineLimit(1)
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }
            }
            .foregroundStyle(isActive ? AppTheme.orangeStrong : AppTheme.textSecondary)
            .padding(.horizontal, isActive ? 10 : 9)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .background(
                Capsule(style: .continuous)
                    .fill(
                        isActive
                            ? LinearGradient(
                                colors: colorScheme == .dark
                                    ? [Color.white.opacity(0.24), Color.white.opacity(0.10)]
                                    : [Color.white.opacity(0.62), Color.white.opacity(0.24)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            : LinearGradient(colors: [Color.clear, Color.clear], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(isActive ? AppTheme.glassStrokeStrong : Color.clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
