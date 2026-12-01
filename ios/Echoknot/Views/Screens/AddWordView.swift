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
    let autoFillCallsRemaining: Int
    let autoFillDailyLimit: Int
    let targetLanguage: String
    let proficiencyLevel: AppProficiencyLevel
    let locale: AppLocale
    let onAdd: (WordDraft) -> Void
    let onQuotaExceeded: () -> Void
    let onConsumeAutoFillCredit: () -> Void
    let onBack: () -> Void

    @State private var word = ""
    @State private var translation = ""
    @State private var sampleUsage = ""
    @State private var sampleUsageTranslation = ""
    @State private var context = ""
    @State private var tags: [String] = []
    @State private var grammar = WordGrammarInfo()
    /// Auto-fill details for `autoFilledWord`; dropped if the word changes before capture.
    @State private var autoFillExpansion: WordEntry.AIExpansion?
    @State private var autoFilledWord = ""
    @State private var newTagText = ""
    @State private var isAutoFilling = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var showAICostPopover = false
    @State private var showDailyQuotaAlert = false
    @State private var showCaptureAnimation = false
    @State private var captureAnimationProgress: CGFloat = 0
    @State private var showEnrichment = false
    @State private var showGrammar = false
    @FocusState private var focusedField: InputField?

    private var contextHints: [String] {
        UIHelpers.contextHints(for: locale)
    }

    private var canCapture: Bool {
        !isSubmitting && AddWordDraftEngine.canCapture(word: word, translation: translation, isAutoFilling: isAutoFilling)
    }

    private var isDailyQuotaExceeded: Bool { autoFillCallsRemaining <= 0 }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 10) {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.title3.weight(.medium))
                            .foregroundStyle(AppTheme.textSecondary)
                            .padding(8)
                            .liquidPill(cornerRadius: 10)
                    }
                    .buttonStyle(.plain)
                    AppScreenHeader(title: I18n.t(locale, "add_title"))
                }

                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 6) {
                        Text(I18n.t(locale, "add_word_label").uppercased())
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                        InfoHintView(label: I18n.t(locale, "add_word_label"), text: I18n.t(locale, "hint_word"))
                    }

                    HStack(alignment: .center, spacing: 10) {
                        TextField(
                            "",
                            text: $word,
                            prompt: Text(I18n.t(locale, "add_word_hint", ["language": UIHelpers.learningLanguageLabel(targetLanguage, locale: locale)]))
                                .foregroundStyle(AppTheme.textSecondary)
                        )
                        // Hero treatment: large, bold, orange — the word is the star
                        .font(.title2.weight(.bold))
                        .foregroundStyle(AppTheme.orangeStrong)
                        .textFieldStyle(.plain)
                        .focused($focusedField, equals: .word)

                        if !word.isEmpty {
                            Button {
                                Task { await handleAutoFill() }
                            } label: {
                                Image(systemName: isAutoFilling ? "bolt.slash.fill" : "bolt.fill")
                                    .foregroundStyle(AppTheme.onAccent)
                                    .font(.system(size: 15, weight: .semibold))
                                    .padding(11)
                                    .background(
                                        (isAutoFilling || aiQuotaExceeded || isDailyQuotaExceeded) ? AppTheme.cardBorder : AppTheme.orangeStrong,
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(AppTheme.glassStrokeInner, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(isAutoFilling || aiQuotaExceeded || isDailyQuotaExceeded)
                            .accessibilityLabel(I18n.t(locale, "add_autofill"))
                        }

                        Button {
                            showAICostPopover.toggle()
                        } label: {
                            Image(systemName: "chart.bar")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .frame(width: 38, height: 38)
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

                    if isDailyQuotaExceeded {
                        Text(I18n.t(locale, "ai_daily_limit_title"))
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(AppTheme.orangeStrong)
                    } else if aiQuotaExceeded {
                        Text(I18n.t(locale, "add_quota_paused"))
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(AppTheme.orangeStrong)
                    } else if autoFillCallsRemaining <= 5 {
                        Text(I18n.t(locale, "ai_autofill_remaining", ["count": autoFillCallsRemaining]))
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(AppTheme.orangeStrong)
                    }
                }
                .flatCard()

                // ── Phase 1: Meaning + sample (shimmer during auto-fill) ──
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        fieldLabel(I18n.t(locale, "add_meaning", ["language": UIHelpers.learnerTranslationLanguageLabel(for: locale)]))
                        textInput(I18n.t(locale, "add_meaning_placeholder"), text: $translation, field: .translation)
                            .shimmer(isActive: isAutoFilling && translation.isEmpty)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        fieldLabel(I18n.t(locale, "add_sample_sentence"))
                        textEditorBox(text: $sampleUsage, field: .sampleUsage, placeholder: I18n.t(locale, "add_sample_sentence_placeholder"), minHeight: 90)
                            .shimmer(isActive: isAutoFilling && sampleUsage.isEmpty)
                        textInput(
                            I18n.t(locale, "add_sample_translation_placeholder", ["language": UIHelpers.learnerTranslationLanguageLabel(for: locale)]),
                            text: $sampleUsageTranslation,
                            field: .sampleUsageTranslation
                        )
                        .shimmer(isActive: isAutoFilling && sampleUsageTranslation.isEmpty)
                    }
                }
                .flatCard()

                // ── "Add details" expansion toggle ──────────────────────
                if !showEnrichment {
                    Button {
                        withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
                            showEnrichment = true
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus.circle")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(AppTheme.textSecondary)
                            Text(I18n.t(locale, "add_add_details"))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(AppTheme.textSecondary)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.down")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.textSecondary.opacity(0.55))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .liquidPill(cornerRadius: 14)
                    }
                    .buttonStyle(SpringyButtonStyle(pressScale: 0.97))
                }

                if showEnrichment {
                    // ── Grammar (collapsible) ─────────────────���───────────
                    VStack(alignment: .leading, spacing: 0) {
                        Button {
                            withAnimation(.spring(response: 0.26, dampingFraction: 0.80)) {
                                showGrammar.toggle()
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Text(I18n.t(locale, "add_grammar_toggle").uppercased())
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.textSecondary)
                                Spacer(minLength: 0)
                                Image(systemName: showGrammar ? "chevron.up" : "chevron.down")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.textSecondary.opacity(0.65))
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(AppTheme.cardBackground.opacity(0.92))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(AppTheme.cardBorder, lineWidth: 1)
                        )

                        if showGrammar {
                            WordGrammarEditorCard(
                                language: targetLanguage,
                                locale: locale,
                                grammar: $grammar
                            )
                            .transition(.opacity.combined(with: .offset(y: -8)))
                        }
                    }

                    // ── Memory anchor ─────────────────────────────────────
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            Text(I18n.t(locale, "add_memory_anchor").uppercased())
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.textSecondary)
                            InfoHintView(label: I18n.t(locale, "add_memory_anchor"), text: I18n.t(locale, "hint_memory_anchor"))
                        }

                        textEditorBox(text: $context, field: .context, placeholder: I18n.t(locale, "add_memory_anchor_placeholder"), minHeight: 92)

                        FlowHintLayout(items: contextHints) { hint in
                            let isActive = context.contains(hint)
                            Button {
                                applyHint(hint)
                            } label: {
                                Text(hint)
                                    .font(.caption.weight(isActive ? .semibold : .regular))
                                    .foregroundStyle(isActive ? AppTheme.onAccent : AppTheme.textPrimary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background {
                                        if isActive {
                                            Capsule(style: .continuous).fill(AppTheme.orange)
                                        } else {
                                            Capsule(style: .continuous).fill(AppTheme.cardBackground.opacity(0.86))
                                        }
                                    }
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .stroke(
                                                isActive ? AppTheme.glassStrokeInner : AppTheme.glassPillStroke,
                                                lineWidth: 1
                                            )
                                    )
                            }
                            .buttonStyle(SpringyButtonStyle())
                            .animation(.spring(response: 0.22, dampingFraction: 0.70), value: isActive)
                        }

                        Text(I18n.t(locale, "add_memory_anchor_quickpick"))
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .flatCard()
                    .transition(.opacity.combined(with: .offset(y: -6)))

                    // ── Tags ────────────────────────���─────────────────────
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
                                        .foregroundStyle(AppTheme.orangeStrong)
                                }
                                .buttonStyle(.plain)
                                .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .animation(.easeInOut(duration: 0.14), value: newTagText.isEmpty)
                    }
                    .flatCard()
                    .transition(.opacity.combined(with: .offset(y: -6)))
                }

                // ── Capture button ────────────────────────────────────────
                Button {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    submit()
                } label: {
                    AppPrimaryActionLabel(
                        systemImage: "plus",
                        title: I18n.t(locale, "add_capture"),
                        isLoading: isSubmitting,
                        foregroundColor: canCapture ? AppTheme.onAccent : AppTheme.disabledForeground
                    )
                    .padding(.vertical, 15)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(
                        canCapture ? AppTheme.orangeStrong : AppTheme.disabledFill,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(canCapture ? AppTheme.glassStrokeInner : AppTheme.cardBorder, lineWidth: 1)
                    )
                }
                .buttonStyle(SpringyButtonStyle(pressScale: 0.96))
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
            Alert(title: Text(I18n.t(locale, "add_title")), message: Text(errorMessage ?? ""), dismissButton: .default(Text(I18n.t(locale, "modal_close"))))
        }
        .alert(I18n.t(locale, "ai_daily_limit_title"), isPresented: $showDailyQuotaAlert) {
            Button(I18n.t(locale, "modal_close"), role: .cancel) {}
        } message: {
            Text(I18n.t(locale, "ai_autofill_limit_body", ["limit": autoFillDailyLimit]))
        }
    }

    @MainActor
    private func handleAutoFill() async {
        guard !word.isEmpty, !aiQuotaExceeded else { return }
        guard !isDailyQuotaExceeded else {
            showDailyQuotaAlert = true
            return
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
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
            if let aiGrammar = result.grammar?.normalized(for: targetLanguage) {
                grammar = aiGrammar
            }
            let etymology = result.etymology.trimmingCharacters(in: .whitespacesAndNewlines)
            autoFillExpansion = WordEntry.AIExpansion(
                exampleSentence: result.sampleUsage,
                etymology: etymology.isEmpty ? nil : etymology,
                synonyms: result.synonyms,
                grammar: result.grammar
            )
            autoFilledWord = word
            onConsumeAutoFillCredit()
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
                showEnrichment = true
            }
        } catch {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            if AIService.isQuotaExceededError(error) {
                onQuotaExceeded()
            }
            errorMessage = I18n.t(locale, "add_autofill_failed", ["message": error.localizedDescription])
        }
    }

    private func submit() {
        guard !isSubmitting else { return }
        focusedField = nil
        guard var draft = AddWordDraftEngine.buildDraft(
            word: word,
            translation: translation,
            isAutoFilling: isAutoFilling,
            sampleUsage: sampleUsage,
            sampleUsageTranslation: sampleUsageTranslation,
            context: context,
            language: targetLanguage,
            tags: tags,
            grammar: grammar
        ) else { return }
        let trimmedWord = word.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedWord == autoFilledWord.trimmingCharacters(in: .whitespacesAndNewlines) {
            draft.aiExpansion = autoFillExpansion
        }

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
            grammar = WordGrammarInfo()
            autoFillExpansion = nil
            autoFilledWord = ""
            newTagText = ""
            withAnimation(.easeInOut(duration: 0.20)) {
                showEnrichment = false
                showGrammar = false
            }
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
                        .allowsHitTesting(false)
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
        .background(AppTheme.cardL2, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(AppTheme.cardBorder, lineWidth: 1)
        )
        .shadow(color: AppTheme.orange.opacity(0.25), radius: 14, x: 0, y: 6)
    }
}

private struct FlowHintLayout<Content: View>: View {
    let items: [String]
    let content: (String) -> Content

    init(items: [String], @ViewBuilder content: @escaping (String) -> Content) {
        self.items = items
        self.content = content
    }

    var body: some View {
        WrappingHintChipLayout(spacing: 8, rowSpacing: 8) {
            ForEach(items, id: \.self) { item in
                content(item)
            }
        }
    }
}

private struct WrappingHintChipLayout: Layout {
    let spacing: CGFloat
    let rowSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                usedWidth = max(usedWidth, x - spacing)
                x = 0
                y += rowHeight + rowSpacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }

        if !subviews.isEmpty {
            usedWidth = max(usedWidth, x - spacing)
            y += rowHeight
        }

        return CGSize(width: proposal.width ?? usedWidth, height: y)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let maxWidth = bounds.width
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.minX + maxWidth {
                x = bounds.minX
                y += rowHeight + rowSpacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
