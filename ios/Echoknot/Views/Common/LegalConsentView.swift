import SwiftUI

struct LegalConsentView: View {
    let locale: AppLocale
    let onAgree: () -> Void
    let onCancel: () -> Void

    private let termsURL = URL(string: "https://tang-spark.no/echoknot-support")!
    private let privacyURL = URL(string: "https://tang-spark.no/echoknot-support")!

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Handle
            Capsule()
                .fill(AppTheme.textSecondary.opacity(0.25))
                .frame(width: 36, height: 4)
                .frame(maxWidth: .infinity)
                .padding(.top, 12)
                .padding(.bottom, 24)

            // Icon
            ZStack {
                Circle()
                    .fill(AppTheme.orange.opacity(colorScheme == .dark ? 0.22 : 0.12))
                Image(systemName: "icloud.and.arrow.up.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(AppTheme.orangeStrong)
            }
            .frame(width: 56, height: 56)
            .padding(.bottom, 16)

            // Title
            Text(I18n.t(locale, "settings_legal_consent_title"))
                .font(AppTheme.pageHeaderFont)
                .foregroundStyle(AppTheme.textPrimary)
                .padding(.bottom, 10)

            // Body
            Text(I18n.t(locale, "settings_legal_consent_body"))
                .font(.custom("PlusJakartaSans-Regular", size: 15))
                .foregroundStyle(AppTheme.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 24)

            // Legal links notice
            legalNotice
                .padding(.bottom, 28)

            // Primary CTA
            Button(action: onAgree) {
                HStack(spacing: 8) {
                    Image(systemName: "apple.logo")
                        .font(.system(size: 15, weight: .semibold))
                    Text(I18n.t(locale, "settings_legal_consent_agree"))
                        .font(.custom("PlusJakartaSans-SemiBold", size: 16))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(colorScheme == .dark ? Color.white : Color.black)
                )
                .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
            }
            .springyButton(pressScale: 0.97)

            // Cancel
            Button(action: onCancel) {
                Text(I18n.t(locale, "settings_legal_consent_cancel"))
                    .font(.custom("PlusJakartaSans-Regular", size: 15))
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color(UIColor.systemBackground))
                .ignoresSafeArea()
        )
    }

    @ViewBuilder
    private var legalNotice: some View {
        let notice = I18n.t(locale, "settings_legal_consent_notice")
        let termsLabel = I18n.t(locale, "settings_terms")
        let privacyLabel = I18n.t(locale, "settings_privacy")

        VStack(alignment: .leading, spacing: 8) {
            Text(notice)
                .font(.custom("PlusJakartaSans-Regular", size: 12))
                .foregroundStyle(AppTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 16) {
                Link(termsLabel, destination: termsURL)
                    .font(.custom("PlusJakartaSans-Medium", size: 12))
                    .foregroundStyle(AppTheme.orange)
                Link(privacyLabel, destination: privacyURL)
                    .font(.custom("PlusJakartaSans-Medium", size: 12))
                    .foregroundStyle(AppTheme.orange)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AppTheme.cardL2)
        )
    }
}
