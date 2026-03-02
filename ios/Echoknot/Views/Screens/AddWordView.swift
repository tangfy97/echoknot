import SwiftUI

struct AddWordView: View {
    private enum InputField: Hashable {
        case word
        case translation
        case sampleUsage
        case sampleUsageTranslation
        case context
    }

    let aiQuotaExceeded: Bool
    let targetLanguage: String
    let proficiencyLevel: AppProficiencyLevel
    let locale: AppLocale
    let onAdd: (WordDraft) -> Void
    let onQuotaExceeded: () -> Void
    let onBack: () -> Void

    @State private var word = ""
    @State private var translation = ""
    @State private var sampleUsage = ""
    @State private var sampleUsageTranslation = ""
    @State private var context = ""
    @State private var tags: [String] = []
    @State private var newTagText = ""
    @State private var isAutoFilling = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var showAICostPopover = false
    @State private var showCaptureAnimation = false
    @State private var captureAnimationProgress: CGFloat = 0
    @FocusState private var focusedField: InputField?

    private var contextHints: [String] {
        UIHelpers.contextHints(for: locale)
    }

    private var canCapture: Bool {
        !isSubmitting && AddWordDraftEngine.canCapture(word: word, translation: translation, isAutoFilling: isAutoFilling)
    }

    var body: some View {
        ZStack {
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
                        .font(AppTheme.pageHeaderFont)
                        .tracking(0.4)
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
                            .focused($focusedField, equals: .word)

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
                    fieldLabel(I18n.t(locale, "add_meaning", ["language": UIHelpers.learnerTranslationLanguageLabel(for: locale)]))
                    textInput(I18n.t(locale, "add_meaning_placeholder"), text: $translation, field: .translation)

                    fieldLabel(I18n.t(locale, "add_sample_sentence"))
                    textEditorBox(text: $sampleUsage, field: .sampleUsage, placeholder: I18n.t(locale, "add_sample_sentence_placeholder"), minHeight: 90)
                    textInput(
                        I18n.t(locale, "add_sample_translation_placeholder", ["language": UIHelpers.learnerTranslationLanguageLabel(for: locale)]),
                        text: $sampleUsageTranslation,
                        field: .sampleUsageTranslation
                    )
                }
                .flatCard()

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Text(I18n.t(locale, "add_memory_anchor").uppercased())
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                        InfoHintView(label: I18n.t(locale, "add_memory_anchor"), text: I18n.t(locale, "hint_memory_anchor"))
                    }

                    textEditorBox(text: $context, field: .context, placeholder: I18n.t(locale, "add_memory_anchor_placeholder"), minHeight: 92)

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

                // Tags section
                VStack(alignment: .leading, spacing: 8) {
                    Text(I18n.t(locale, "tags").uppercased())
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary)

                    if !tags.isEmpty {
                        FlowHintLayout(items: tags) { tag in
                            HStack(spacing: 4) {
                                Text(tag)
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textPrimary)
                                Button {
                                    tags.removeAll { $0 == tag }
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(AppTheme.textSecondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .liquidPill(cornerRadius: 999)
                        }
                    }

                    HStack(spacing: 8) {
                        TextField(
                            "",
                            text: $newTagText,
                            prompt: Text(I18n.t(locale, "add_tag_placeholder"))
                                .foregroundStyle(AppTheme.textSecondary)
                        )
                        .font(.subheadline)
                        .submitLabel(.done)
                        .onSubmit { commitNewTag() }

                        if !newTagText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Button { commitNewTag() } label: {
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: 17))
                                    .foregroundStyle(AppTheme.orange)
                            }
                            .buttonStyle(.plain)
                            .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .animation(.easeInOut(duration: 0.14), value: newTagText.isEmpty)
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
                    .disabled(!canCapture)
                    .opacity(canCapture ? (isSubmitting ? 0.82 : 1) : 0.52)
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    focusedField = nil
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)

            if showCaptureAnimation {
                CaptureKnotAnimationView(progress: captureAnimationProgress)
                    .transition(.opacity.combined(with: .scale))
                    .allowsHitTesting(false)
            }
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
            let result = try await AIService.autoFillWord(
                word: word,
                targetLanguage: targetLanguage,
                learnerLocale: locale,
                proficiencyLevel: proficiencyLevel
            )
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
        guard !isSubmitting else { return }
        focusedField = nil
        guard let draft = AddWordDraftEngine.buildDraft(
            word: word,
            translation: translation,
            isAutoFilling: isAutoFilling,
            sampleUsage: sampleUsage,
            sampleUsageTranslation: sampleUsageTranslation,
            context: context,
            language: targetLanguage,
            tags: tags
        ) else { return }

        isSubmitting = true
        showCaptureAnimation = true
        captureAnimationProgress = 0
        withAnimation(.easeOut(duration: 0.56)) {
            captureAnimationProgress = 1
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) {
            onAdd(draft)

            word = ""
            translation = ""
            sampleUsage = ""
            sampleUsageTranslation = ""
            context = ""
            tags = []
            newTagText = ""
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.82) {
            withAnimation(.easeInOut(duration: 0.2)) {
                showCaptureAnimation = false
            }
            captureAnimationProgress = 0
            isSubmitting = false
        }
    }

    private func commitNewTag() {
        let tag = newTagText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tag.isEmpty, !tags.contains(tag) else {
            newTagText = ""
            return
        }
        tags.append(tag)
        newTagText = ""
    }

    private func applyHint(_ hint: String) {
        context = AddWordDraftEngine.applyHint(hint, to: context)
    }

    @ViewBuilder
    private func fieldLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption.weight(.semibold))
            .foregroundStyle(AppTheme.textSecondary)
    }

    @ViewBuilder
    private func textInput(_ placeholder: String, text: Binding<String>, field: InputField) -> some View {
        TextField(
            "",
            text: text,
            prompt: Text(placeholder)
                .foregroundStyle(AppTheme.textSecondary)
        )
            .font(.subheadline)
            .textFieldStyle(.plain)
            .focused($focusedField, equals: field)
            .padding(12)
            .liquidPill(cornerRadius: 14)
    }

    @ViewBuilder
    private func textEditorBox(text: Binding<String>, field: InputField, placeholder: String, minHeight: CGFloat) -> some View {
        TextEditor(text: text)
            .font(.subheadline)
            .focused($focusedField, equals: field)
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

private struct CaptureKnotAnimationView: View {
    let progress: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .stroke(AppTheme.orange.opacity(0.9 - (0.9 * progress)), lineWidth: 2.2)
                .frame(width: 68 + (32 * progress), height: 68 + (32 * progress))
                .scaleEffect(0.88 + (0.22 * progress))

            KnotTieSymbol(size: 28 + (6 * progress), color: AppTheme.orangeStrong)
                .rotationEffect(.degrees(Double(220 * progress)))
                .scaleEffect(0.92 + (0.26 * progress))
        }
        .padding(18)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.62), lineWidth: 1)
        )
        .shadow(color: AppTheme.orange.opacity(0.25), radius: 14, x: 0, y: 6)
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
