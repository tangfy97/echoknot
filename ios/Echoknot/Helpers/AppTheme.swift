import SwiftUI
import UIKit

enum AppTheme {

    // MARK: – Accent: muted pastel terracotta (oklch 67% 0.058 38 light / oklch 75% 0.058 43 dark)
    static let orange = dynamicColor(
        light: UIColor(red: 0.71, green: 0.54, blue: 0.48, alpha: 1),   // oklch 67% 0.058 38 – dusty terracotta
        dark:  UIColor(red: 0.81, green: 0.64, blue: 0.57, alpha: 1)    // oklch 75% 0.058 43 – soft warm amber
    )
    static let orangeStrong = dynamicColor(
        light: UIColor(red: 0.53, green: 0.37, blue: 0.32, alpha: 1),   // oklch 52% 0.058 38 – deeper dusty terracotta
        dark:  UIColor(red: 0.78, green: 0.61, blue: 0.54, alpha: 1)    // oklch 70% 0.058 43 – muted amber
    )

    // MARK: – Page background: warm linen / stone (bumped chroma for deliberate warmth)
    static let pageBackground = dynamicColor(
        light: UIColor(red: 0.98, green: 0.96, blue: 0.93, alpha: 1),   // oklch 97% 0.022 70 – warm linen
        dark:  UIColor(red: 0.07, green: 0.09, blue: 0.12, alpha: 1)    // #121720
    )
    static let pageTop = dynamicColor(
        light: UIColor(red: 0.98, green: 0.96, blue: 0.93, alpha: 1),   // oklch 97.5% 0.022 70 – warm linen top
        dark:  UIColor(red: 0.09, green: 0.12, blue: 0.17, alpha: 1)    // #171E2B
    )
    static let pageBottom = dynamicColor(
        light: UIColor(red: 0.95, green: 0.90, blue: 0.84, alpha: 1),   // oklch 93.5% 0.025 66 – warm stone
        dark:  UIColor(red: 0.05, green: 0.07, blue: 0.11, alpha: 1)    // #0D121C
    )

    // MARK: – Card depth: L2 / L3 warm-tinted nested surfaces
    static let cardL2 = dynamicColor(
        light: UIColor(red: 0.98, green: 0.94, blue: 0.89, alpha: 1),   // oklch 96% 0.020 69 – warm nested surface
        dark:  UIColor(red: 0.14, green: 0.12, blue: 0.10, alpha: 1)
    )
    static let cardL3 = dynamicColor(
        light: UIColor(red: 0.95, green: 0.89, blue: 0.82, alpha: 1),   // oklch 92.5% 0.028 67 – warm chip/pill bg
        dark:  UIColor(red: 0.18, green: 0.15, blue: 0.13, alpha: 1)
    )

    // MARK: – Accent tint: for selected states and muted tag pills
    static let accentBg = dynamicColor(
        light: UIColor(red: 0.97, green: 0.92, blue: 0.86, alpha: 1),   // oklch 94.5% 0.036 68 – warm accent tint
        dark:  UIColor(red: 0.25, green: 0.18, blue: 0.14, alpha: 0.80)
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
        light: UIColor(red: 0.71, green: 0.54, blue: 0.48, alpha: 0.14),
        dark:  UIColor(red: 0.81, green: 0.64, blue: 0.57, alpha: 0.22)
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
        light: UIColor(red: 0.53, green: 0.37, blue: 0.32, alpha: 1),
        dark:  UIColor(red: 0.95, green: 0.84, blue: 0.76, alpha: 1)
    )

    // MARK: – Part-of-speech accent colours (muted, readable in both modes)
    static func posColor(for pos: WordPartOfSpeech?) -> Color {
        switch pos {
        case .noun:
            return dynamicColor(
                light: UIColor(red: 0.32, green: 0.47, blue: 0.70, alpha: 1),   // steel blue
                dark:  UIColor(red: 0.48, green: 0.67, blue: 0.90, alpha: 1)
            )
        case .verb:
            return dynamicColor(
                light: UIColor(red: 0.76, green: 0.40, blue: 0.18, alpha: 1),   // warm amber
                dark:  UIColor(red: 0.95, green: 0.62, blue: 0.36, alpha: 1)
            )
        case .adjective:
            return dynamicColor(
                light: UIColor(red: 0.28, green: 0.58, blue: 0.44, alpha: 1),   // sage green
                dark:  UIColor(red: 0.44, green: 0.76, blue: 0.60, alpha: 1)
            )
        case .adverb:
            return dynamicColor(
                light: UIColor(red: 0.52, green: 0.38, blue: 0.72, alpha: 1),   // soft lavender
                dark:  UIColor(red: 0.72, green: 0.58, blue: 0.90, alpha: 1)
            )
        case .phrase:
            return dynamicColor(
                light: UIColor(red: 0.68, green: 0.36, blue: 0.54, alpha: 1),   // dusty rose
                dark:  UIColor(red: 0.86, green: 0.56, blue: 0.72, alpha: 1)
            )
        default:
            return dynamicColor(
                light: UIColor(red: 0.55, green: 0.52, blue: 0.48, alpha: 1),
                dark:  UIColor(red: 0.68, green: 0.64, blue: 0.58, alpha: 1)
            )
        }
    }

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
    var cornerRadius: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                AppTheme.cardBackground.opacity(colorScheme == .dark ? 0.94 : 0.98),
                                AppTheme.cardBackground.opacity(colorScheme == .dark ? 0.82 : 0.90)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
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
            .shadow(
                color: AppTheme.glassShadow.opacity(colorScheme == .dark ? 0.82 : 0.60),
                radius: colorScheme == .dark ? 10 : 6,
                x: 0,
                y: 3
            )
    }
}

struct LiquidGlassPillModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 12

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                AppTheme.cardBackground.opacity(colorScheme == .dark ? 0.90 : 0.96),
                                AppTheme.cardBackground.opacity(colorScheme == .dark ? 0.78 : 0.86)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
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
    var pressScale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressScale : 1.0)
            .animation(
                .easeOut(duration: 0.08),
                value: configuration.isPressed
            )
    }
}

struct ShimmerModifier: ViewModifier {
    @State private var phase: CGFloat = -1
    var isActive: Bool

    func body(content: Content) -> some View {
        if isActive {
            content
                .overlay(
                    GeometryReader { geo in
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0),
                                .init(color: Color.white.opacity(0.45), location: 0.4),
                                .init(color: .clear, location: 0.8)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: geo.size.width * 2)
                        .offset(x: phase * geo.size.width * 2)
                        .clipped()
                    }
                    .clipped()
                )
                .onAppear {
                    withAnimation(.linear(duration: 1.1).repeatForever(autoreverses: false)) {
                        phase = 1
                    }
                }
        } else {
            content
        }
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

    func shimmer(isActive: Bool) -> some View {
        modifier(ShimmerModifier(isActive: isActive))
    }
}
