import SwiftUI

struct KnotLinkedPairView: View {
    let source: String
    let target: String
    var sourceFont: Font = .subheadline.weight(.semibold)
    var targetFont: Font = .subheadline.weight(.semibold)
    var sourceColor: Color = AppTheme.orange
    var targetColor: Color = AppTheme.textPrimary
    var lineLimit: Int = 1
    var symbolSize: CGFloat = 13
    var connectorSpacing: CGFloat = 6
    var connectorColor: Color = AppTheme.orange

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: connectorSpacing) {
            Text(source.trimmingCharacters(in: .whitespacesAndNewlines))
                .font(sourceFont)
                .foregroundStyle(sourceColor)
                .lineLimit(lineLimit)
                .truncationMode(.tail)
                .layoutPriority(1)
            KnotTieSymbol(size: symbolSize, color: connectorColor)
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

    var body: some View {
        Text("♾️")
            .font(.system(size: size, weight: .regular, design: .rounded))
            .frame(width: size * 1.45, height: size * 1.0)
            .alignmentGuide(.firstTextBaseline) { dimensions in
                dimensions[.firstTextBaseline]
            }
            .accessibilityHidden(true)
    }
}
