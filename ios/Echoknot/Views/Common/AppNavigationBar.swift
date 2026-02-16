import SwiftUI

struct AppNavigationBar: View {
    @Binding var screen: AppController.Screen
    let locale: AppLocale

    var body: some View {
        HStack(spacing: 4) {
            navButton(icon: "link", title: I18n.t(locale, "nav_knots"), target: .dashboard)
            navButton(icon: "sparkles", title: I18n.t(locale, "nav_echo"), target: .echo)
            navButton(icon: "gearshape", title: I18n.t(locale, "nav_settings"), target: .settings)
        }
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.white.opacity(0.55))
                .frame(height: 1)
        }
        .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: -2)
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
            .foregroundStyle(isActive ? AppTheme.orangeStrong : AppTheme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isActive ? Color.white.opacity(0.36) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isActive ? Color.white.opacity(0.65) : Color.clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
