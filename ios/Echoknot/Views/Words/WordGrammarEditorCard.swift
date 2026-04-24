import SwiftUI

struct WordGrammarEditorCard: View {
    let language: String
    let locale: AppLocale
    @Binding var grammar: WordGrammarInfo

    private var partOfSpeechOptions: [WordPartOfSpeech] {
        WordPartOfSpeech.allCases
    }

    private var articleOptions: [String] {
        UIHelpers.grammarArticleOptions(for: language, partOfSpeech: grammar.partOfSpeech)
    }

    private var visibleFields: [WordGrammarField] {
        UIHelpers.grammarFields(for: grammar.partOfSpeech, language: language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(I18n.t(locale, "grammar_section_title").uppercased())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                Text(I18n.t(locale, "grammar_section_subtitle"))
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            WordGrammarChipGrid(items: partOfSpeechOptions, minimumWidth: 92) { partOfSpeech in
                Button {
                    grammar.partOfSpeech = partOfSpeech
                } label: {
                    Text(UIHelpers.wordPartOfSpeechLabel(partOfSpeech, locale: locale))
                        .font(.caption.weight(grammar.partOfSpeech == partOfSpeech ? .semibold : .regular))
                        .foregroundStyle(grammar.partOfSpeech == partOfSpeech ? AppTheme.onAccent : AppTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background {
                            Capsule(style: .continuous)
                                .fill(grammar.partOfSpeech == partOfSpeech ? AppTheme.orange : AppTheme.pageBackground.opacity(0.92))
                        }
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(grammar.partOfSpeech == partOfSpeech ? AppTheme.glassStrokeInner : AppTheme.cardBorder, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }

            if grammar.partOfSpeech == .noun {
                VStack(alignment: .leading, spacing: 8) {
                    Text(I18n.t(locale, "grammar_article").uppercased())
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary)

                    if articleOptions.isEmpty {
                        TextField(
                            "",
                            text: $grammar.article,
                            prompt: Text(I18n.t(locale, "grammar_article_placeholder"))
                                .foregroundStyle(AppTheme.textSecondary)
                        )
                        .font(.subheadline)
                        .padding(12)
                        .liquidPill(cornerRadius: 14)
                    } else {
                        WordGrammarChipGrid(items: articleOptions, minimumWidth: 74) { option in
                            Button {
                                grammar.article = option
                            } label: {
                                Text(option)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(grammar.article == option ? AppTheme.onAccent : AppTheme.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .background {
                                        Capsule(style: .continuous)
                                            .fill(grammar.article == option ? AppTheme.orange : AppTheme.pageBackground.opacity(0.92))
                                    }
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .stroke(grammar.article == option ? AppTheme.glassStrokeInner : AppTheme.cardBorder, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            ForEach(visibleFields, id: \.rawValue) { field in
                VStack(alignment: .leading, spacing: 8) {
                    Text(UIHelpers.grammarFieldLabel(field, locale: locale).uppercased())
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                    TextField(
                        "",
                        text: binding(for: field),
                        prompt: Text(UIHelpers.grammarFieldLabel(field, locale: locale))
                            .foregroundStyle(AppTheme.textSecondary)
                    )
                    .font(.subheadline)
                    .padding(12)
                    .liquidPill(cornerRadius: 14)
                }
            }
        }
        .flatCard()
    }

    private func binding(for field: WordGrammarField) -> Binding<String> {
        Binding(
            get: { grammar.value(for: field) },
            set: { grammar.setValue($0, for: field) }
        )
    }
}

private struct WordGrammarChipGrid<Item: Hashable, Content: View>: View {
    let items: [Item]
    let minimumWidth: CGFloat
    let content: (Item) -> Content

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: minimumWidth), spacing: 8)],
            alignment: .leading,
            spacing: 8
        ) {
            ForEach(items, id: \.self) { item in
                content(item)
            }
        }
    }
}
