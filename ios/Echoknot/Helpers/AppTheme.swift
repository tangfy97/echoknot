import SwiftUI

enum AppTheme {
    static let orange = Color(red: 0.93, green: 0.47, blue: 0.16)
    static let orangeStrong = Color(red: 0.82, green: 0.36, blue: 0.07)

    static let pageBackground = Color(red: 0.94, green: 0.95, blue: 0.97)
    static let pageTop = Color(red: 0.95, green: 0.97, blue: 0.99)
    static let pageBottom = Color(red: 0.90, green: 0.93, blue: 0.97)

    static let cardBackground = Color.white.opacity(0.42)
    static let cardBorder = Color.white.opacity(0.62)
    static let textPrimary = Color(red: 0.12, green: 0.15, blue: 0.21)
    static let textSecondary = Color(red: 0.34, green: 0.40, blue: 0.50)
}

struct LiquidGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(14)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.85), Color.white.opacity(0.30)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius - 1, style: .continuous)
                    .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
                    .blur(radius: 0.2)
            )
            .shadow(color: Color.black.opacity(0.08), radius: 16, x: 0, y: 8)
    }
}

struct LiquidGlassPillModifier: ViewModifier {
    var cornerRadius: CGFloat = 12

    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.white.opacity(0.55), lineWidth: 1)
            )
    }
}

extension View {
    func flatCard() -> some View {
        modifier(LiquidGlassCardModifier())
    }

    func liquidPill(cornerRadius: CGFloat = 12) -> some View {
        modifier(LiquidGlassPillModifier(cornerRadius: cornerRadius))
    }
}
