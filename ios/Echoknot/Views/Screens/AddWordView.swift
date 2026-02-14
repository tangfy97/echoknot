import SwiftUI

struct AddWordView: View {
    let aiQuotaExceeded: Bool
    let targetLanguage: String
    let locale: AppLocale
    let onAdd: (WordDraft) -> Void
    let onQuotaExceeded: () -> Void
    let onBack: () -> Void

    @State private var word = ""
    @State private var translation = ""
    @State private var sampleUsage = ""
    @State private var sampleUsageTranslation = ""
    @State private var context = ""
    @State private var isAutoFilling = false
    @State private var errorMessage: String?

    private var contextHints: [String] {
        UIHelpers.contextHints(for: locale)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.title3.weight(.medium))
                            .foregroundStyle(AppTheme.textSecondary)
                            .padding(8)
                            .background(AppTheme.cardBackground)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(AppTheme.cardBorder, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    Text(I18n.t(locale, "add_title"))
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                }

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Text(I18n.t(locale, "add_word_label").uppercased())
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                        InfoHintView(label: I18n.t(locale, "add_word_label"), text: I18n.t(locale, "hint_word"))
                    }

                    HStack(spacing: 8) {
                        TextField(I18n.t(locale, "add_word_hint", ["language": UIHelpers.learningLanguageLabel(targetLanguage, locale: locale)]), text: $word)
                            .font(.system(size: 24, weight: .semibold, design: .rounded))

                        if !word.isEmpty {
                            Button {
                                Task { await handleAutoFill() }
                            } label: {
                                Image(systemName: "bolt.fill")
                                    .foregroundStyle(.white)
                                    .padding(10)
                                    .background((isAutoFilling || aiQuotaExceeded) ? AppTheme.cardBorder : AppTheme.orange)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                            .disabled(isAutoFilling || aiQuotaExceeded)
                        }
                    }
                    .padding(12)
                    .background(AppTheme.cardBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(AppTheme.cardBorder, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                    Text(I18n.t(locale, "add_autofill_info"))
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)

                    if aiQuotaExceeded {
                        Text(I18n.t(locale, "add_quota_paused"))
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(AppTheme.orange)
                    }
                }
                .flatCard()

                VStack(alignment: .leading, spacing: 14) {
                    fieldLabel(I18n.t(locale, "add_meaning"))
                    textInput(I18n.t(locale, "add_meaning_placeholder"), text: $translation)

                    fieldLabel(I18n.t(locale, "add_sample_sentence"))
                    textEditorBox(text: $sampleUsage, placeholder: I18n.t(locale, "add_sample_sentence_placeholder"), minHeight: 90)
                    textEditorBox(text: $sampleUsageTranslation, placeholder: I18n.t(locale, "add_sample_translation_placeholder"), minHeight: 76)
                }
                .flatCard()

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Text(I18n.t(locale, "add_memory_anchor").uppercased())
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                        InfoHintView(label: I18n.t(locale, "add_memory_anchor"), text: I18n.t(locale, "hint_memory_anchor"))
                    }

                    textEditorBox(text: $context, placeholder: I18n.t(locale, "add_memory_anchor_placeholder"), minHeight: 92)

                    FlowHintLayout(items: contextHints) { hint in
                        Button(hint) {
                            applyHint(hint)
                        }
                        .font(.caption)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(AppTheme.cardBackground)
                        .overlay(
                            Capsule()
                                .stroke(AppTheme.cardBorder, lineWidth: 1)
                        )
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                    }

                    Text(I18n.t(locale, "add_memory_anchor_quickpick"))
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .flatCard()

                Button {
                    submit()
                } label: {
                    Text(I18n.t(locale, "add_capture"))
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background((word.isEmpty || (translation.isEmpty && !isAutoFilling)) ? AppTheme.cardBorder : AppTheme.orange)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .disabled(word.isEmpty || (translation.isEmpty && !isAutoFilling))
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 96)
        }
        .alert(isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Alert(title: Text(I18n.t(locale, "add_title")), message: Text(errorMessage ?? ""), dismissButton: .default(Text("OK")))
        }
    }

    @MainActor
    private func handleAutoFill() async {
        guard !word.isEmpty, !aiQuotaExceeded else { return }
        isAutoFilling = true
        defer { isAutoFilling = false }

        do {
            let result = try await AIService.autoFillWord(word: word, targetLanguage: targetLanguage)
            translation = result.translation
            sampleUsage = result.sampleUsage
            sampleUsageTranslation = result.sampleUsageTranslation
        } catch {
            if AIService.isQuotaExceededError(error) {
                onQuotaExceeded()
            }
            errorMessage = I18n.t(locale, "add_autofill_failed", ["message": error.localizedDescription])
        }
    }

    private func submit() {
        guard !word.isEmpty, !(translation.isEmpty && !isAutoFilling) else { return }

        let draft = WordDraft(
            word: word,
            translation: translation.isEmpty ? "..." : translation,
            sampleUsage: sampleUsage,
            sampleUsageTranslation: sampleUsageTranslation,
            context: context,
            language: targetLanguage,
            tags: []
        )

        onAdd(draft)

        word = ""
        translation = ""
        sampleUsage = ""
        sampleUsageTranslation = ""
        context = ""
    }

    private func applyHint(_ hint: String) {
        if context.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            context = hint
            return
        }

        if context.contains(hint) { return }
        context += " · \(hint)"
    }

    @ViewBuilder
    private func fieldLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption.weight(.semibold))
            .foregroundStyle(AppTheme.textSecondary)
    }

    @ViewBuilder
    private func textInput(_ placeholder: String, text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .textFieldStyle(.plain)
            .padding(12)
            .background(AppTheme.cardBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(AppTheme.cardBorder, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private func textEditorBox(text: Binding<String>, placeholder: String, minHeight: CGFloat) -> some View {
        TextEditor(text: text)
            .frame(minHeight: minHeight)
            .padding(8)
            .background(AppTheme.cardBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(AppTheme.cardBorder, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(alignment: .topLeading) {
                if text.wrappedValue.isEmpty {
                    Text(placeholder)
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.top, 16)
                        .padding(.leading, 14)
                }
            }
    }
}

private struct FlowHintLayout<Content: View>: View {
    let items: [String]
    let content: (String) -> Content

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
            ForEach(items, id: \.self) { item in
                content(item)
            }
        }
    }
}
