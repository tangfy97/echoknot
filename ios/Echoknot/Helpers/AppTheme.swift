import SwiftUI

enum AppTheme {
    static let orange = Color(red: 0.92, green: 0.45, blue: 0.13)
    static let pageBackground = Color(red: 0.97, green: 0.96, blue: 0.94)
    static let cardBackground = Color.white
    static let cardBorder = Color(red: 0.88, green: 0.86, blue: 0.82)
    static let textPrimary = Color(red: 0.12, green: 0.12, blue: 0.12)
    static let textSecondary = Color(red: 0.45, green: 0.45, blue: 0.45)
}

struct FlatCardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(14)
            .background(AppTheme.cardBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(AppTheme.cardBorder, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

extension View {
    func flatCard() -> some View {
        modifier(FlatCardModifier())
    }
}
