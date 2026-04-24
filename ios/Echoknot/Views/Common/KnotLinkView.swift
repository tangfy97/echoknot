import SwiftUI

struct KnotLinkedPairView: View {
    let source: String
    let target: String
    var sourceFont: Font = .subheadline.weight(.semibold)
    var targetFont: Font = .subheadline.weight(.semibold)
    var sourceColor: Color = AppTheme.orangeStrong
    var targetColor: Color = AppTheme.textPrimary
    var lineLimit: Int = 1
    var symbolSize: CGFloat = 13
    var connectorSpacing: CGFloat = 6
    var connectorColor: Color = AppTheme.orange
    var useLiquidGlassConnector: Bool = true

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: connectorSpacing) {
            Text(source.trimmingCharacters(in: .whitespacesAndNewlines))
                .font(sourceFont)
                .foregroundStyle(sourceColor)
                .lineLimit(lineLimit)
                .truncationMode(.tail)
                .layoutPriority(1)
            KnotTieSymbol(size: symbolSize, color: connectorColor, useLiquidGlass: useLiquidGlassConnector)
            Text(target.trimmingCharacters(in: .whitespacesAndNewlines))
                .font(targetFont)
                .foregroundStyle(targetColor)
                .lineLimit(lineLimit)
                .truncationMode(.tail)
                .layoutPriority(1)
        }
    }
}

struct KnotTieSymbol: View {
    let size: CGFloat
    let color: Color
    var useLiquidGlass: Bool = true
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var shouldUseLiquidGlass: Bool {
        useLiquidGlass && !reduceTransparency
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.42, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: shouldUseLiquidGlass
                            ? [
                                AppTheme.cardBackground.opacity(colorScheme == .dark ? 0.88 : 0.96),
                                AppTheme.cardBackground.opacity(colorScheme == .dark ? 0.74 : 0.84)
                            ]
                            : [
                                AppTheme.glassStrokeStrong.opacity(colorScheme == .dark ? 0.18 : 0.68),
                                AppTheme.glassStrokeSoft.opacity(colorScheme == .dark ? 0.14 : 0.54)
                            ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            RoundedRectangle(cornerRadius: size * 0.42, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [AppTheme.glassStrokeStrong, AppTheme.glassStrokeSoft],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.8
                )

            RoundedRectangle(cornerRadius: size * 0.4, style: .continuous)
                .stroke(color.opacity(colorScheme == .dark ? 0.30 : 0.18), lineWidth: 0.5)

            Text("∞")
                .font(.system(size: size * 0.96, weight: .semibold, design: .rounded))
                .foregroundStyle(colorScheme == .dark ? AppTheme.orangeStrong : color)
        }
        .overlay(alignment: .top) {
            if shouldUseLiquidGlass {
                Capsule(style: .continuous)
                    .fill(AppTheme.glassStrokeSoft)
                    .frame(width: size * 0.66, height: 1)
                    .offset(y: size * 0.08)
            }
        }
        .frame(width: size * 1.55, height: size * 1.1)
            .alignmentGuide(.firstTextBaseline) { dimensions in
                dimensions[.firstTextBaseline]
            }
            .accessibilityHidden(true)
    }
}
