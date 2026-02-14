import SwiftUI

struct AppFooterView: View {
    let locale: AppLocale

    var body: some View {
        let copyright = I18n.t(locale, "footer_copyright")

        VStack(spacing: 4) {
            Text(copyright)
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
            Link("TangSpark", destination: URL(string: "https://tang-spark.no")!)
                .font(.caption2)
                .foregroundStyle(AppTheme.textPrimary)
                .underline()
        }
        .tint(AppTheme.textPrimary)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
        .padding(.top, 12)
    }
}
