import SwiftUI

struct KnotDetailSheet: View {
    let entry: WordEntry
    let locale: AppLocale
    let onDelete: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.word)
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                        Text(entry.translation)
                            .font(.headline)
                            .foregroundStyle(AppTheme.orange)
                    }
                    Spacer()
                    Button(I18n.t(locale, "modal_close")) {
                        dismiss()
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(AppTheme.cardBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(AppTheme.cardBorder, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .buttonStyle(.plain)
                }

                HStack(spacing: 10) {
                    card(label: I18n.t(locale, "modal_language"), value: UIHelpers.learningLanguageLabel(entry.language, locale: locale))
                    card(label: I18n.t(locale, "modal_captured"), value: "\(UIHelpers.formatDate(entry.createdAt, locale: locale)) · \(UIHelpers.formatTime(entry.createdAt, locale: locale))")
                }

                detailBlock(title: I18n.t(locale, "modal_usage")) {
                    Text(entry.sampleUsage?.isEmpty == false ? entry.sampleUsage! : I18n.t(locale, "modal_no_sample"))
                    if let sampleTranslation = entry.sampleUsageTranslation, !sampleTranslation.isEmpty {
                        Text(sampleTranslation)
                            .font(.footnote)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }

                detailBlock(title: I18n.t(locale, "modal_memory_anchor")) {
                    Text(entry.context?.isEmpty == false ? entry.context! : I18n.t(locale, "modal_no_anchor"))
                }

                if let expansion = entry.aiExpansion {
                    detailBlock(title: I18n.t(locale, "modal_ai_context")) {
                        Text(expansion.exampleSentence)
                        if let etymology = expansion.etymology, !etymology.isEmpty {
                            Text(I18n.t(locale, "modal_etymology", ["value": etymology]))
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        if !expansion.synonyms.isEmpty {
                            FlowLayout(items: expansion.synonyms) { synonym in
                                Text(synonym)
                                    .font(.caption)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(AppTheme.cardBackground)
                                    .overlay(
                                        Capsule()
                                            .stroke(AppTheme.cardBorder, lineWidth: 1)
                                    )
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }

                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Text(I18n.t(locale, "modal_delete_knot"))
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(AppTheme.orange)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
            }
            .padding(16)
        }
        .confirmationDialog(
            I18n.t(locale, "confirm_delete"),
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button(I18n.t(locale, "delete"), role: .destructive) {
                onDelete(entry.id)
                dismiss()
            }
            Button(I18n.t(locale, "modal_close"), role: .cancel) {}
        }
    }

    @ViewBuilder
    private func card(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
            Text(value)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textPrimary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .flatCard()
    }

    @ViewBuilder
    private func detailBlock<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
            content()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .flatCard()
    }
}

private struct FlowLayout<Content: View>: View {
    let items: [String]
    let content: (String) -> Content

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 70), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { item in
                content(item)
            }
        }
    }
}
