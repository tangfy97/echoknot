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
                        KnotLinkedPairView(
                            source: entry.word,
                            target: entry.translation,
                            sourceFont: .system(size: 30, weight: .bold, design: .rounded),
                            targetFont: .headline,
                            sourceColor: AppTheme.orange,
                            targetColor: AppTheme.textPrimary,
                            lineLimit: 2,
                            symbolSize: 16
                        )
                    }
                    Spacer()
                    Button(I18n.t(locale, "modal_close")) {
                        dismiss()
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .liquidPill(cornerRadius: 10)
                    .buttonStyle(.plain)
                }

                HStack(spacing: 10) {
                    card(label: I18n.t(locale, "modal_language"), value: UIHelpers.learningLanguageLabel(entry.language, locale: locale))
                    card(label: I18n.t(locale, "modal_captured"), value: "\(UIHelpers.formatDate(entry.createdAt, locale: locale)) · \(UIHelpers.formatTime(entry.createdAt, locale: locale))")
                }

                detailBlock(title: I18n.t(locale, "modal_usage")) {
                    if let sample = entry.sampleUsage, !sample.isEmpty {
                        Text(UIHelpers.highlightedSampleSentence(sample, knot: entry.word))
                    } else {
                        Text(I18n.t(locale, "modal_no_sample"))
                    }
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
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .liquidPill(cornerRadius: 999)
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
                        .background(AppTheme.orange, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .foregroundStyle(.white)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.white.opacity(0.62), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 24)
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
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
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, rawItem in
                let item = rawItem.trimmingCharacters(in: .whitespacesAndNewlines)
                if !item.isEmpty {
                    content(item)
                }
            }
        }
    }
}
