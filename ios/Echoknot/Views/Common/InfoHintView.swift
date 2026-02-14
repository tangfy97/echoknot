import SwiftUI

struct InfoHintView: View {
    let label: String
    let text: String

    @State private var isOpen = false

    var body: some View {
        Button {
            isOpen.toggle()
        } label: {
            Image(systemName: "info.circle")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
        }
        .buttonStyle(.plain)
        .popover(isPresented: $isOpen, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
            Text(text)
                .font(.system(size: 13, weight: .regular, design: .rounded))
                .foregroundStyle(AppTheme.textPrimary)
                .multilineTextAlignment(.leading)
                .padding(10)
                .frame(width: 220, alignment: .leading)
                .background(AppTheme.cardBackground)
                .presentationCompactAdaptation(.popover)
        }
        .accessibilityLabel(label)
    }
}
