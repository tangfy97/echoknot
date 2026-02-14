import SwiftUI

struct AppNavigationBar: View {
    @Binding var screen: AppController.Screen
    let locale: AppLocale

    var body: some View {
        HStack(spacing: 0) {
            navButton(icon: "link", title: I18n.t(locale, "nav_knots"), target: .dashboard)
            navButton(icon: "sparkles", title: I18n.t(locale, "nav_echo"), target: .echo)
            navButton(icon: "gearshape", title: settingsTitle, target: .settings)
        }
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background(AppTheme.cardBackground)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(AppTheme.cardBorder)
                .frame(height: 1)
        }
    }

    private var settingsTitle: String {
        locale == .en ? "Setting" : I18n.t(locale, "nav_settings")
    }

    @ViewBuilder
    private func navButton(icon: String, title: String, target: AppController.Screen) -> some View {
        let isActive = screen == target
        Button {
            screen = target
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .tracking(0.7)
            }
            .foregroundStyle(isActive ? AppTheme.orange : AppTheme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
