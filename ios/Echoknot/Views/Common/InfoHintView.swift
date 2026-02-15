import SwiftUI

struct InfoHintView: View {
    let label: String
    let text: String

    @State private var isOpen = false

    var body: some View {
        Button {
            isOpen.toggle()
        } label: {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(AppTheme.textSecondary.opacity(0.85))
        }
        .buttonStyle(.plain)
        .echoknotInfoPopover(isPresented: $isOpen, title: label, text: text)
        .accessibilityLabel(label)
    }
}

struct InfoPopoverCard: View {
    let title: String
    let text: String
    var emphasis: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title.uppercased())
                .font(.caption.weight(.bold))
                .foregroundStyle(AppTheme.orangeStrong)
                .tracking(0.8)

            Text(text)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppTheme.textPrimary)
                .lineSpacing(3)
                .multilineTextAlignment(.leading)

            if let emphasis, !emphasis.isEmpty {
                Text(emphasis)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppTheme.orangeStrong)
            }
        }
        .padding(14)
        .frame(width: 272, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.98))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(AppTheme.cardBorder, lineWidth: 1.1)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 7)
        .padding(6)
    }
}

extension View {
    func echoknotInfoPopover(
        isPresented: Binding<Bool>,
        title: String,
        text: String,
        emphasis: String? = nil
    ) -> some View {
        popover(isPresented: isPresented, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
            InfoPopoverCard(title: title, text: text, emphasis: emphasis)
                .presentationCompactAdaptation(.popover)
        }
    }
}
