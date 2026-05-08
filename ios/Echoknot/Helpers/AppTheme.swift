import SwiftUI
import UIKit

enum AppTheme {

    // MARK: – Accent: muted monochrome clay
    static let orange = dynamicColor(
        light: UIColor(red: 0.70, green: 0.55, blue: 0.49, alpha: 1),
        dark:  UIColor(red: 0.74, green: 0.62, blue: 0.56, alpha: 1)
    )
    static let orangeStrong = dynamicColor(
        light: UIColor(red: 0.50, green: 0.37, blue: 0.32, alpha: 1),
        dark:  UIColor(red: 0.78, green: 0.66, blue: 0.59, alpha: 1)
    )
    static let onAccent = dynamicColor(
        light: UIColor(red: 1.00, green: 0.97, blue: 0.93, alpha: 1),
        dark:  UIColor(red: 0.16, green: 0.12, blue: 0.10, alpha: 1)
    )

    // MARK: – Page background: warm linen / smoked umber
    static let pageBackground = dynamicColor(
        light: UIColor(red: 0.98, green: 0.96, blue: 0.93, alpha: 1),
        dark:  UIColor(red: 0.095, green: 0.085, blue: 0.075, alpha: 1)
    )
    static let pageTop = dynamicColor(
        light: UIColor(red: 0.99, green: 0.97, blue: 0.94, alpha: 1),
        dark:  UIColor(red: 0.12, green: 0.105, blue: 0.095, alpha: 1)
    )
    static let pageBottom = dynamicColor(
        light: UIColor(red: 0.94, green: 0.89, blue: 0.83, alpha: 1),
        dark:  UIColor(red: 0.07, green: 0.062, blue: 0.056, alpha: 1)
    )

    // MARK: – Card depth: L2 / L3 warm-tinted nested surfaces
    static let cardL2 = dynamicColor(
        light: UIColor(red: 0.97, green: 0.93, blue: 0.88, alpha: 1),
        dark:  UIColor(red: 0.17, green: 0.145, blue: 0.125, alpha: 1)
    )
    static let cardL3 = dynamicColor(
        light: UIColor(red: 0.93, green: 0.87, blue: 0.80, alpha: 1),
        dark:  UIColor(red: 0.22, green: 0.18, blue: 0.155, alpha: 1)
    )

    // MARK: – Accent tint: for selected states and muted tag pills
    static let accentBg = dynamicColor(
        light: UIColor(red: 0.90, green: 0.80, blue: 0.71, alpha: 1),
        dark:  UIColor(red: 0.34, green: 0.25, blue: 0.20, alpha: 0.94)
    )

    // MARK: – Card surface: warm white tint
    static let cardBackground = dynamicColor(
        light: UIColor(red: 0.99, green: 0.96, blue: 0.92, alpha: 0.68),
        dark:  UIColor(red: 0.72, green: 0.62, blue: 0.55, alpha: 0.11)
    )
    static let cardBorder = dynamicColor(
        light: UIColor(red: 0.73, green: 0.62, blue: 0.53, alpha: 0.24),
        dark:  UIColor(red: 0.86, green: 0.76, blue: 0.68, alpha: 0.22)
    )

    // MARK: – Text: warm near-black / warm off-white
    static let textPrimary = dynamicColor(
        light: UIColor(red: 0.13, green: 0.105, blue: 0.085, alpha: 1),
        dark:  UIColor(red: 0.92, green: 0.88, blue: 0.82, alpha: 1)
    )
    static let textSecondary = dynamicColor(
        light: UIColor(red: 0.43, green: 0.36, blue: 0.30, alpha: 1),
        dark:  UIColor(red: 0.66, green: 0.60, blue: 0.54, alpha: 1)
    )

    // MARK: – Glow: apricot warmth (replaces cold blue-white)
    static let glowPrimary = dynamicColor(
        light: UIColor(red: 0.95, green: 0.86, blue: 0.76, alpha: 0.44),
        dark:  UIColor(red: 0.58, green: 0.46, blue: 0.38, alpha: 0.13)
    )
    static let glowAccent = dynamicColor(
        light: UIColor(red: 0.64, green: 0.49, blue: 0.42, alpha: 0.10),
        dark:  UIColor(red: 0.72, green: 0.57, blue: 0.48, alpha: 0.16)
    )

    // MARK: – Glass strokes
    static let glassStrokeStrong = dynamicColor(
        light: UIColor(red: 0.72, green: 0.61, blue: 0.52, alpha: 0.28),
        dark:  UIColor(red: 0.90, green: 0.80, blue: 0.70, alpha: 0.24)
    )
    static let glassStrokeSoft = dynamicColor(
        light: UIColor(red: 0.72, green: 0.61, blue: 0.52, alpha: 0.10),
        dark:  UIColor(red: 0.90, green: 0.80, blue: 0.70, alpha: 0.08)
    )
    static let glassStrokeInner = dynamicColor(
        light: UIColor(red: 0.72, green: 0.61, blue: 0.52, alpha: 0.12),
        dark:  UIColor(red: 0.90, green: 0.80, blue: 0.70, alpha: 0.10)
    )
    static let glassPillStroke = dynamicColor(
        light: UIColor(red: 0.72, green: 0.61, blue: 0.52, alpha: 0.26),
        dark:  UIColor(red: 0.90, green: 0.80, blue: 0.70, alpha: 0.22)
    )
    static let glassShadow = dynamicColor(
        light: UIColor(red: 0.22, green: 0.14, blue: 0.08, alpha: 0.13),
        dark:  UIColor(red: 0.00, green: 0.00, blue: 0.00, alpha: 0.34)
    )
    static let disabledFill = dynamicColor(
        light: UIColor(red: 0.78, green: 0.68, blue: 0.60, alpha: 0.42),
        dark:  UIColor(red: 0.52, green: 0.43, blue: 0.37, alpha: 0.42)
    )
    static let disabledForeground = dynamicColor(
        light: UIColor(red: 0.49, green: 0.42, blue: 0.36, alpha: 0.62),
        dark:  UIColor(red: 0.72, green: 0.64, blue: 0.58, alpha: 0.62)
    )
    static let destructive = dynamicColor(
        light: UIColor(red: 0.57, green: 0.34, blue: 0.29, alpha: 1),
        dark:  UIColor(red: 0.82, green: 0.57, blue: 0.49, alpha: 1)
    )

    // MARK: – Story highlight: warm amber tones
    static let storyHighlightBackground = dynamicColor(
        light: UIColor(red: 0.90, green: 0.78, blue: 0.66, alpha: 1.00),
        dark:  UIColor(red: 0.50, green: 0.35, blue: 0.27, alpha: 0.72)
    )
    static let storyHighlightForeground = dynamicColor(
        light: UIColor(red: 0.38, green: 0.26, blue: 0.21, alpha: 1),
        dark:  UIColor(red: 0.94, green: 0.84, blue: 0.74, alpha: 1)
    )

    // MARK: – Part-of-speech accent tones
    static func posColor(for pos: WordPartOfSpeech?) -> Color {
        switch pos {
        case .noun:
            return dynamicColor(
                light: UIColor(red: 0.38, green: 0.47, blue: 0.65, alpha: 1),
                dark:  UIColor(red: 0.62, green: 0.70, blue: 0.86, alpha: 1)
            )
        case .verb:
            return dynamicColor(
                light: UIColor(red: 0.65, green: 0.45, blue: 0.30, alpha: 1),
                dark:  UIColor(red: 0.84, green: 0.66, blue: 0.46, alpha: 1)
            )
        case .adjective:
            return dynamicColor(
                light: UIColor(red: 0.35, green: 0.54, blue: 0.43, alpha: 1),
                dark:  UIColor(red: 0.56, green: 0.73, blue: 0.62, alpha: 1)
            )
        case .adverb:
            return dynamicColor(
                light: UIColor(red: 0.50, green: 0.42, blue: 0.65, alpha: 1),
                dark:  UIColor(red: 0.70, green: 0.63, blue: 0.84, alpha: 1)
            )
        case .pronoun:
            return dynamicColor(
                light: UIColor(red: 0.62, green: 0.42, blue: 0.54, alpha: 1),
                dark:  UIColor(red: 0.80, green: 0.62, blue: 0.72, alpha: 1)
            )
        case .preposition:
            return dynamicColor(
                light: UIColor(red: 0.35, green: 0.55, blue: 0.58, alpha: 1),
                dark:  UIColor(red: 0.58, green: 0.76, blue: 0.78, alpha: 1)
            )
        case .conjunction:
            return dynamicColor(
                light: UIColor(red: 0.60, green: 0.52, blue: 0.30, alpha: 1),
                dark:  UIColor(red: 0.80, green: 0.72, blue: 0.48, alpha: 1)
            )
        case .determiner:
            return dynamicColor(
                light: UIColor(red: 0.48, green: 0.49, blue: 0.40, alpha: 1),
                dark:  UIColor(red: 0.70, green: 0.71, blue: 0.60, alpha: 1)
            )
        case .interjection:
            return dynamicColor(
                light: UIColor(red: 0.67, green: 0.39, blue: 0.36, alpha: 1),
                dark:  UIColor(red: 0.86, green: 0.60, blue: 0.56, alpha: 1)
            )
        case .numeral:
            return dynamicColor(
                light: UIColor(red: 0.33, green: 0.50, blue: 0.66, alpha: 1),
                dark:  UIColor(red: 0.56, green: 0.70, blue: 0.84, alpha: 1)
            )
        case .particle:
            return dynamicColor(
                light: UIColor(red: 0.43, green: 0.55, blue: 0.36, alpha: 1),
                dark:  UIColor(red: 0.64, green: 0.74, blue: 0.55, alpha: 1)
            )
        case .phrase:
            return dynamicColor(
                light: UIColor(red: 0.58, green: 0.42, blue: 0.62, alpha: 1),
                dark:  UIColor(red: 0.78, green: 0.64, blue: 0.82, alpha: 1)
            )
        default:
            return dynamicColor(
                light: UIColor(red: 0.48, green: 0.42, blue: 0.36, alpha: 1),
                dark:  UIColor(red: 0.74, green: 0.66, blue: 0.59, alpha: 1)
            )
        }
    }

    private static func dynamicColor(light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    // MARK: – Sync status
    static let syncSuccess = dynamicColor(
        light: UIColor(red: 0.45, green: 0.38, blue: 0.32, alpha: 1),
        dark:  UIColor(red: 0.74, green: 0.66, blue: 0.58, alpha: 1)
    )

    // MARK: – Typography (Plus Jakarta Sans)
    static var pageHeaderFont: Font {
        .system(.largeTitle, design: .serif, weight: .semibold)
    }

    static var pageSubtitleFont: Font {
        .custom("PlusJakartaSans-Regular", size: 15, relativeTo: .subheadline)
    }

    static var pageEyebrowFont: Font {
        .custom("PlusJakartaSans-SemiBold", size: 11, relativeTo: .caption2)
    }

    static func jakartaSans(_ weight: JakartaWeight, size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(weight.postScriptName, size: size, relativeTo: style)
    }

    enum JakartaWeight {
        case light, regular, medium, semiBold, bold
        var postScriptName: String {
            switch self {
            case .light:    return "PlusJakartaSans-Light"
            case .regular:  return "PlusJakartaSans-Regular"
            case .medium:   return "PlusJakartaSans-Medium"
            case .semiBold: return "PlusJakartaSans-SemiBold"
            case .bold:     return "PlusJakartaSans-Bold"
            }
        }
    }
}

// MARK: – View modifiers

struct LiquidGlassCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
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

struct AppScreenHeader<Trailing: View>: View {
    let eyebrow: String?
    let title: String
    let subtitle: String?
    let trailing: Trailing

    init(
        eyebrow: String? = nil,
        title: String,
        subtitle: String? = nil,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.eyebrow = eyebrow
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                if let eyebrow, !eyebrow.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(eyebrow.uppercased())
                        .font(AppTheme.pageEyebrowFont)
                        .foregroundStyle(AppTheme.orangeStrong.opacity(0.82))
                }

                Text(title)
                    .font(AppTheme.pageHeaderFont)
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.86)

                if let subtitle {
                    Text(subtitle)
                        .font(AppTheme.pageSubtitleFont)
                        .foregroundStyle(AppTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .layoutPriority(1)

            Spacer(minLength: 8)
            trailing
        }
    }
}

struct AppPrimaryActionLabel: View {
    let systemImage: String
    let title: String
    var isLoading: Bool = false
    var foregroundColor: Color = AppTheme.onAccent

    var body: some View {
        HStack(spacing: 8) {
            if isLoading {
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(foregroundColor)
                    .scaleEffect(0.82)
                    .frame(width: 18, height: 18)
            } else {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .bold))
                    .frame(width: 18, height: 18)
            }

            Text(title)
                .font(.headline.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .allowsTightening(true)
                .layoutPriority(1)
        }
        .foregroundStyle(foregroundColor)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
    }
}

extension AppScreenHeader where Trailing == EmptyView {
    init(eyebrow: String? = nil, title: String, subtitle: String? = nil) {
        self.init(eyebrow: eyebrow, title: title, subtitle: subtitle) {
            EmptyView()
        }
    }
}

struct ShimmerModifier: ViewModifier {
    @State private var phase: CGFloat = -1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var isActive: Bool

    func body(content: Content) -> some View {
        if isActive && !reduceMotion {
            content
                .overlay(
                    GeometryReader { geo in
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0),
                                .init(color: AppTheme.glassStrokeStrong.opacity(0.45), location: 0.4),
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
