import SwiftUI

struct AppFooterView: View {
    let locale: AppLocale

    var body: some View {
        let copyright = I18n.t(locale, "footer_copyright")

        VStack(spacing: 4) {
            Text(copyright)
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
            if let url = URL(string: "https://tang-spark.no") {
                Link("TangSpark", destination: url)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textPrimary)
                    .underline()
            }
        }
        .tint(AppTheme.textPrimary)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
        .padding(.top, 12)
    }
}
