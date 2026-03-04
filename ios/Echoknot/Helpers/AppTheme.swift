import SwiftUI
import UIKit

enum AppTheme {

    // MARK: – Accent: terracotta amber (warm, earthy – replaces neon orange)
    static let orange = dynamicColor(
        light: UIColor(red: 0.80, green: 0.37, blue: 0.17, alpha: 1),   // #CC5E2B – rich terracotta
        dark:  UIColor(red: 0.93, green: 0.53, blue: 0.29, alpha: 1)    // #ED874A – warm amber
    )
    static let orangeStrong = dynamicColor(
        light: UIColor(red: 0.66, green: 0.27, blue: 0.08, alpha: 1),   // #A84514
        dark:  UIColor(red: 1.00, green: 0.68, blue: 0.42, alpha: 1)    // #FFAD6B
    )

    // MARK: – Page background: warm linen / stone (replaces cold blue-grey)
    static let pageBackground = dynamicColor(
        light: UIColor(red: 0.97, green: 0.95, blue: 0.93, alpha: 1),   // #F7F2ED – warm linen
        dark:  UIColor(red: 0.07, green: 0.09, blue: 0.12, alpha: 1)    // #121720
    )
    static let pageTop = dynamicColor(
        light: UIColor(red: 0.97, green: 0.95, blue: 0.94, alpha: 1),   // #F7F2F0 – warm linen top
        dark:  UIColor(red: 0.09, green: 0.12, blue: 0.17, alpha: 1)    // #171E2B
    )
    static let pageBottom = dynamicColor(
        light: UIColor(red: 0.92, green: 0.88, blue: 0.84, alpha: 1),   // #EBE0D6 – warm stone
        dark:  UIColor(red: 0.05, green: 0.07, blue: 0.11, alpha: 1)    // #0D121C
    )

    // MARK: – Card surface: warm white tint
    static let cardBackground = dynamicColor(
        light: UIColor(red: 1.00, green: 0.98, blue: 0.96, alpha: 0.55), // warm-white tinted glass
        dark:  UIColor(white: 1, alpha: 0.09)
    )
    static let cardBorder = dynamicColor(
        light: UIColor(white: 1, alpha: 0.62),
        dark:  UIColor(white: 1, alpha: 0.20)
    )

    // MARK: – Text: warm near-black / warm off-white
    static let textPrimary = dynamicColor(
        light: UIColor(red: 0.13, green: 0.11, blue: 0.09, alpha: 1),   // #211C17 – warm near-black
        dark:  UIColor(red: 0.92, green: 0.90, blue: 0.86, alpha: 1)    // #EBE6DB – warm off-white
    )
    static let textSecondary = dynamicColor(
        light: UIColor(red: 0.44, green: 0.38, blue: 0.32, alpha: 1),   // #705E52 – warm mid-tone
        dark:  UIColor(red: 0.65, green: 0.61, blue: 0.56, alpha: 1)    // #A69C8F – warm grey
    )

    // MARK: – Glow: apricot warmth (replaces cold blue-white)
    static let glowPrimary = dynamicColor(
        light: UIColor(red: 0.99, green: 0.90, blue: 0.82, alpha: 0.65), // soft apricot
        dark:  UIColor(red: 0.55, green: 0.50, blue: 0.44, alpha: 0.20)
    )
    static let glowAccent = dynamicColor(
        light: UIColor(red: 0.80, green: 0.37, blue: 0.17, alpha: 0.14),
        dark:  UIColor(red: 0.93, green: 0.53, blue: 0.29, alpha: 0.22)
    )

    // MARK: – Glass strokes
    static let glassStrokeStrong = dynamicColor(
        light: UIColor(white: 1, alpha: 0.85),
        dark:  UIColor(white: 1, alpha: 0.30)
    )
    static let glassStrokeSoft = dynamicColor(
        light: UIColor(white: 1, alpha: 0.28),
        dark:  UIColor(white: 1, alpha: 0.10)
    )
    static let glassStrokeInner = dynamicColor(
        light: UIColor(white: 1, alpha: 0.18),
        dark:  UIColor(white: 1, alpha: 0.12)
    )
    static let glassPillStroke = dynamicColor(
        light: UIColor(white: 1, alpha: 0.55),
        dark:  UIColor(white: 1, alpha: 0.26)
    )
    static let glassShadow = dynamicColor(
        light: UIColor(red: 0.20, green: 0.12, blue: 0.06, alpha: 0.07), // warm shadow tint
        dark:  UIColor(white: 0, alpha: 0.35)
    )

    // MARK: – Story highlight: warm amber tones
    static let storyHighlightBackground = dynamicColor(
        light: UIColor(red: 1.00, green: 0.94, blue: 0.86, alpha: 0.92), // warm cream
        dark:  UIColor(red: 0.93, green: 0.53, blue: 0.29, alpha: 0.32)
    )
    static let storyHighlightForeground = dynamicColor(
        light: UIColor(red: 0.66, green: 0.27, blue: 0.08, alpha: 1),
        dark:  UIColor(red: 1.00, green: 0.88, blue: 0.70, alpha: 1)
    )

    private static func dynamicColor(light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    // MARK: – Typography: Nordic editorial — serif for headers, system for body
    /// Uses New York (serif) on device for an editorial, Nordic-magazine feel.
    static var pageHeaderFont: Font {
        .system(size: 34, weight: .bold, design: .serif)
    }

    static var pageSubtitleFont: Font {
        .system(size: 15, weight: .regular)
    }
}

// MARK: – View modifiers

struct LiquidGlassCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var cornerRadius: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(16)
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
            .shadow(color: AppTheme.glassShadow, radius: colorScheme == .dark ? 20 : 14, x: 0, y: 6)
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

// MARK: – Springy press interaction (Scandinavian tactility)

/// Scales down gently on press — works on any Button.
struct SpringyButtonStyle: ButtonStyle {
    var pressScale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressScale : 1.0)
            .animation(
                .spring(response: 0.22, dampingFraction: 0.68),
                value: configuration.isPressed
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

    /// Applies a gentle spring press scale — use instead of .buttonStyle(.plain) on primary actions.
    func springyButton(pressScale: CGFloat = 0.94) -> some View {
        buttonStyle(SpringyButtonStyle(pressScale: pressScale))
    }
}
