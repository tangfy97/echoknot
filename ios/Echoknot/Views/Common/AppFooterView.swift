import SwiftUI

struct AppFooterView: View {
    let locale: AppLocale

    var body: some View {
        let copyright = I18n.t(locale, "footer_copyright")

        VStack(spacing: 4) {
            Text(copyright)
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .tint(AppTheme.textPrimary)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
        .padding(.top, 12)
    }
}
