import SwiftUI
import UIKit

enum AppTheme {
    static let orange = dynamicColor(
        light: UIColor(red: 0.93, green: 0.47, blue: 0.16, alpha: 1),
        dark: UIColor(red: 1.00, green: 0.60, blue: 0.24, alpha: 1)
    )
    static let orangeStrong = dynamicColor(
        light: UIColor(red: 0.82, green: 0.36, blue: 0.07, alpha: 1),
        dark: UIColor(red: 1.00, green: 0.72, blue: 0.34, alpha: 1)
    )

    static let pageBackground = dynamicColor(
        light: UIColor(red: 0.94, green: 0.95, blue: 0.97, alpha: 1),
        dark: UIColor(red: 0.07, green: 0.09, blue: 0.12, alpha: 1)
    )
    static let pageTop = dynamicColor(
        light: UIColor(red: 0.95, green: 0.97, blue: 0.99, alpha: 1),
        dark: UIColor(red: 0.09, green: 0.12, blue: 0.17, alpha: 1)
    )
    static let pageBottom = dynamicColor(
        light: UIColor(red: 0.90, green: 0.93, blue: 0.97, alpha: 1),
        dark: UIColor(red: 0.05, green: 0.07, blue: 0.11, alpha: 1)
    )

    static let cardBackground = dynamicColor(
        light: UIColor(white: 1, alpha: 0.42),
        dark: UIColor(white: 1, alpha: 0.09)
    )
    static let cardBorder = dynamicColor(
        light: UIColor(white: 1, alpha: 0.62),
        dark: UIColor(white: 1, alpha: 0.20)
    )
    static let textPrimary = dynamicColor(
        light: UIColor(red: 0.12, green: 0.15, blue: 0.21, alpha: 1),
        dark: UIColor(red: 0.90, green: 0.93, blue: 0.98, alpha: 1)
    )
    static let textSecondary = dynamicColor(
        light: UIColor(red: 0.34, green: 0.40, blue: 0.50, alpha: 1),
        dark: UIColor(red: 0.66, green: 0.72, blue: 0.81, alpha: 1)
    )

    static let glowPrimary = dynamicColor(
        light: UIColor(white: 1, alpha: 0.35),
        dark: UIColor(red: 0.57, green: 0.66, blue: 0.82, alpha: 0.18)
    )
    static let glowAccent = dynamicColor(
        light: UIColor(red: 0.93, green: 0.47, blue: 0.16, alpha: 0.14),
        dark: UIColor(red: 1.00, green: 0.60, blue: 0.24, alpha: 0.22)
    )

    static let glassStrokeStrong = dynamicColor(
        light: UIColor(white: 1, alpha: 0.85),
        dark: UIColor(white: 1, alpha: 0.30)
    )
    static let glassStrokeSoft = dynamicColor(
        light: UIColor(white: 1, alpha: 0.30),
        dark: UIColor(white: 1, alpha: 0.10)
    )
    static let glassStrokeInner = dynamicColor(
        light: UIColor(white: 1, alpha: 0.20),
        dark: UIColor(white: 1, alpha: 0.12)
    )
    static let glassPillStroke = dynamicColor(
        light: UIColor(white: 1, alpha: 0.55),
        dark: UIColor(white: 1, alpha: 0.26)
    )
    static let glassShadow = dynamicColor(
        light: UIColor(white: 0, alpha: 0.08),
        dark: UIColor(white: 0, alpha: 0.35)
    )
    static let storyHighlightBackground = dynamicColor(
        light: UIColor(white: 1, alpha: 0.66),
        dark: UIColor(red: 1.00, green: 0.67, blue: 0.28, alpha: 0.32)
    )
    static let storyHighlightForeground = dynamicColor(
        light: UIColor(red: 0.82, green: 0.36, blue: 0.07, alpha: 1),
        dark: UIColor(red: 1.00, green: 0.88, blue: 0.70, alpha: 1)
    )

    private static func dynamicColor(light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    static var pageHeaderFont: Font {
        .custom("AvenirNext-DemiBold", size: 34, relativeTo: .largeTitle)
    }

    static var pageSubtitleFont: Font {
        .custom("AvenirNext-Regular", size: 15, relativeTo: .subheadline)
    }
}

struct LiquidGlassCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var cornerRadius: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(14)
            .background(
                Group {
                    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    if reduceTransparency {
                        shape.fill(AppTheme.cardBackground.opacity(colorScheme == .dark ? 1 : 0.95))
                    } else {
                        shape.fill(.ultraThinMaterial)
                    }
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [AppTheme.glassStrokeStrong, AppTheme.glassStrokeSoft],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius - 1, style: .continuous)
                    .stroke(AppTheme.glassStrokeInner, lineWidth: colorScheme == .dark ? 0.7 : 0.5)
                    .blur(radius: 0.2)
            )
            .shadow(color: AppTheme.glassShadow, radius: colorScheme == .dark ? 20 : 16, x: 0, y: 8)
    }
}

struct LiquidGlassPillModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var cornerRadius: CGFloat = 12

    func body(content: Content) -> some View {
        content
            .background(
                Group {
                    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    if reduceTransparency {
                        shape.fill(AppTheme.cardBackground.opacity(colorScheme == .dark ? 1 : 0.95))
                    } else {
                        shape.fill(.ultraThinMaterial)
                    }
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(AppTheme.glassPillStroke, lineWidth: colorScheme == .dark ? 1.1 : 1)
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
