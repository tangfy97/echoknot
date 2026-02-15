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
    @State private var showAICostPopover = false

    private var contextHints: [String] {
        UIHelpers.contextHints(for: locale)
    }

    private var canCapture: Bool {
        !word.isEmpty && !(translation.isEmpty && !isAutoFilling)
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
                            .liquidPill(cornerRadius: 10)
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
                        TextField(
                            "",
                            text: $word,
                            prompt: Text(I18n.t(locale, "add_word_hint", ["language": UIHelpers.learningLanguageLabel(targetLanguage, locale: locale)]))
                                .foregroundStyle(AppTheme.textSecondary)
                        )
                            .font(.subheadline.weight(.semibold))
                            .textFieldStyle(.plain)
                            .frame(minHeight: 22, alignment: .center)

                        if !word.isEmpty {
                            Button {
                                Task { await handleAutoFill() }
                            } label: {
                                Image(systemName: "bolt.fill")
                                    .foregroundStyle(.white)
                                    .padding(10)
                                    .background((isAutoFilling || aiQuotaExceeded) ? AppTheme.cardBorder : AppTheme.orange, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(Color.white.opacity(0.62), lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(isAutoFilling || aiQuotaExceeded)
                        }

                        Button {
                            showAICostPopover.toggle()
                        } label: {
                            Image(systemName: "sparkles")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .frame(width: 36, height: 36)
                                .liquidPill(cornerRadius: 12)
                        }
                        .buttonStyle(.plain)
                        .echoknotInfoPopover(
                            isPresented: $showAICostPopover,
                            title: I18n.t(locale, "settings_cost_title"),
                            text: I18n.t(locale, "settings_cost_body"),
                            emphasis: aiQuotaExceeded ? I18n.t(locale, "settings_cost_quota") : nil
                        )
                    }
                    .padding(12)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.white.opacity(0.62), lineWidth: 1)
                    )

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
                    textInput(I18n.t(locale, "add_sample_translation_placeholder"), text: $sampleUsageTranslation)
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
                        .foregroundStyle(AppTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .liquidPill(cornerRadius: 999)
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
                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .bold))
                        Text(I18n.t(locale, "add_capture"))
                            .font(.headline.weight(.bold))
                    }
                    .shadow(color: Color.black.opacity(0.18), radius: 0, x: 0, y: 1)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(AppTheme.orange, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.white.opacity(0.65), lineWidth: 1)
                    )
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .allowsHitTesting(canCapture)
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
        TextField(
            "",
            text: text,
            prompt: Text(placeholder)
                .foregroundStyle(AppTheme.textSecondary)
        )
            .font(.subheadline)
            .textFieldStyle(.plain)
            .padding(12)
            .liquidPill(cornerRadius: 14)
    }

    @ViewBuilder
    private func textEditorBox(text: Binding<String>, placeholder: String, minHeight: CGFloat) -> some View {
        TextEditor(text: text)
            .font(.subheadline)
            .frame(minHeight: minHeight)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .liquidPill(cornerRadius: 14)
            .overlay(alignment: .topLeading) {
                if text.wrappedValue.isEmpty {
                    Text(placeholder)
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.top, 14)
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
