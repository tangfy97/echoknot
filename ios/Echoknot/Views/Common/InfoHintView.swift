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
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary.opacity(0.95))
                .tracking(0.5)

            Text(text)
                .font(.footnote)
                .foregroundStyle(AppTheme.textSecondary)
                .lineSpacing(4)
                .multilineTextAlignment(.leading)

            if let emphasis, !emphasis.isEmpty {
                Text(emphasis)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(minWidth: 240, maxWidth: 320, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(0.55), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 10, x: 0, y: 5)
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
