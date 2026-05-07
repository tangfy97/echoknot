import SwiftUI

struct KnotDetailSheet: View {
    let entry: WordEntry
    let locale: AppLocale
    let onDelete: (String) -> Void
    var onEdit: ((String, WordDraft) -> Void)? = nil
    var onRefreshDetails: ((String) async throws -> WordEntry)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var currentEntry: WordEntry
    @State private var confirmDelete = false
    @State private var confirmDiscardEdit = false
    @State private var isEditing = false
    @State private var copiedWord = false
    @State private var isRefreshingDetails = false
    @State private var refreshErrorMessage: String?
    @State private var confirmRefreshDetails = false
    @State private var showExpandedGrammar = false
    @State private var showSecondaryDetails = false

    // Edit-mode draft fields
    @State private var draftWord = ""
    @State private var draftTranslation = ""
    @State private var draftSampleUsage = ""
    @State private var draftSampleTranslation = ""
    @State private var draftContext = ""
    @State private var draftTags: [String] = []
    @State private var draftGrammar = WordGrammarInfo()
    @State private var newTagText = ""

    init(
        entry: WordEntry,
        locale: AppLocale,
        onDelete: @escaping (String) -> Void,
        onEdit: ((String, WordDraft) -> Void)? = nil,
        onRefreshDetails: ((String) async throws -> WordEntry)? = nil
    ) {
        self.entry = entry
        self.locale = locale
        self.onDelete = onDelete
        self.onEdit = onEdit
        self.onRefreshDetails = onRefreshDetails
        _currentEntry = State(initialValue: entry)
    }

    private var createdMetaLine: String {
        UIHelpers.formatDate(currentEntry.createdAt, locale: locale)
    }

    private var heroPOS: WordPartOfSpeech? {
        currentEntry.effectiveGrammar?.partOfSpeech
    }

    private var primaryExampleSentence: String? {
        normalizedText(currentEntry.sampleUsage)
            ?? normalizedText(currentEntry.aiExpansion?.exampleSentence)
    }

    private var primaryExampleTranslation: String? {
        normalizedText(currentEntry.sampleUsageTranslation)
    }

    private var alternateExampleSentence: String? {
        let alternate = normalizedText(currentEntry.aiExpansion?.exampleSentence)
        guard let alternate else { return nil }
        guard alternate != primaryExampleSentence else { return nil }
        return alternate
    }

    private var trimmedSynonyms: [String] {
        (currentEntry.aiExpansion?.synonyms ?? [])
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private var trimmedExampleClauses: [String] {
        (currentEntry.aiExpansion?.exampleClauses ?? [])
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private var hasSecondaryDetails: Bool {
        alternateExampleSentence != nil
            || !trimmedExampleClauses.isEmpty
            || !trimmedSynonyms.isEmpty
            || normalizedText(currentEntry.aiExpansion?.etymology) != nil
            || normalizedText(currentEntry.context) != nil
            || !currentEntry.tags.isEmpty
            || !secondaryGrammarItems.isEmpty
    }

    private var shouldShowGrammarCard: Bool {
        currentEntry.effectiveGrammar?.hasContent == true || onRefreshDetails != nil
    }

    private var secondaryDetailsHint: String {
        var parts: [String] = []
        if alternateExampleSentence != nil || !trimmedExampleClauses.isEmpty { parts.append("Examples") }
        if !trimmedSynonyms.isEmpty { parts.append("Synonyms") }
        if normalizedText(currentEntry.aiExpansion?.etymology) != nil { parts.append("Etymology") }
        if !currentEntry.tags.isEmpty { parts.append("Tags") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if isEditing {
                    editHeader
                    editForm
                } else {
                    viewHeader
                    viewContent
                }
            }
            .padding(.top, 24)
            .padding(.horizontal, 18)
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .confirmationDialog(
            I18n.t(locale, "echo_edit_discard_title"),
            isPresented: $confirmDiscardEdit,
            titleVisibility: .visible
        ) {
            Button(I18n.t(locale, "echo_edit_discard_confirm"), role: .destructive) {
                isEditing = false
            }
            Button(I18n.t(locale, "modal_close"), role: .cancel) {}
        } message: {
            Text(I18n.t(locale, "echo_edit_discard_body"))
        }
        .confirmationDialog(
            I18n.t(locale, "confirm_delete"),
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button(I18n.t(locale, "delete"), role: .destructive) {
                onDelete(currentEntry.id)
                dismiss()
            }
            Button(I18n.t(locale, "modal_close"), role: .cancel) {}
        }
        .confirmationDialog(
            I18n.t(locale, "refresh_ai_usage_confirm_title"),
            isPresented: $confirmRefreshDetails,
            titleVisibility: .visible
        ) {
            Button(I18n.t(locale, "refresh_ai_usage_confirm_button")) {
                Task { await refreshDetails() }
            }
            Button(I18n.t(locale, "modal_close"), role: .cancel) {}
        } message: {
            Text(I18n.t(locale, "refresh_ai_usage_confirm_body"))
        }
        .alert(
            I18n.t(locale, "detail_refresh_failed_title"),
            isPresented: Binding(
                get: { refreshErrorMessage != nil },
                set: { if !$0 { refreshErrorMessage = nil } }
            )
        ) {
            Button(I18n.t(locale, "modal_close"), role: .cancel) {}
        } message: {
            Text(refreshErrorMessage ?? "")
        }
    }

    // MARK: - View Mode

    @ViewBuilder
    private var viewHeader: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    wordHeadline
                        .lineLimit(1)
                        .minimumScaleFactor(0.68)

                    Text(currentEntry.translation)
                        .font(.system(size: 22, weight: .semibold, design: .rounded).italic())
                        .foregroundStyle(AppTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 6) {
                        Text(UIHelpers.learningLanguageLabel(currentEntry.language, locale: locale))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.orangeStrong)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(AppTheme.storyHighlightBackground)
                            )

                        if let pos = heroPOS {
                            let posColor = AppTheme.posColor(for: pos)
                            Text(UIHelpers.wordPartOfSpeechLabel(pos, locale: locale))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(posColor)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(posColor.opacity(0.12))
                                )
                        }
                    }

                    Text(createdMetaLine)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let grammar = currentEntry.effectiveGrammar,
                       let headline = normalizedText(grammar.headlineInfo) {
                        Text(headline)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .layoutPriority(1)

                Spacer(minLength: 12)
                headerActions
            }
        }
        .flatCard()
    }

    @ViewBuilder
    private var viewContent: some View {
        if let sentence = primaryExampleSentence {
            VStack(alignment: .leading, spacing: 12) {
                Text(I18n.t(locale, "modal_usage").uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)

                Text(UIHelpers.highlightedSampleSentence(sentence, knot: currentEntry.word))
                    .font(.system(size: 17, weight: .medium, design: .rounded))
                    .lineSpacing(2)
                    .foregroundStyle(AppTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                if let translation = primaryExampleTranslation {
                    Text(translation)
                        .font(.subheadline.italic())
                        .foregroundStyle(AppTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 4)
            .flatCard()
        }

        if shouldShowGrammarCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(I18n.t(locale, "detail_grammar").uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)

                grammarContent(currentEntry.effectiveGrammar)
            }
            .flatCard()
        }

        if hasSecondaryDetails {
            DisclosureGroup(isExpanded: $showSecondaryDetails) {
                VStack(alignment: .leading, spacing: 16) {
                    if let alternateExampleSentence {
                        detailSection(title: I18n.t(locale, "detail_extra_example")) {
                            Text(alternateExampleSentence)
                        }
                    }

                    if !secondaryGrammarItems.isEmpty {
                        detailSection(title: I18n.t(locale, "detail_language_notes")) {
                            grammarItemList(secondaryGrammarItems)
                        }
                    }

                    if !trimmedExampleClauses.isEmpty {
                        detailSection(title: I18n.t(locale, "detail_example_clauses")) {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(trimmedExampleClauses, id: \.self) { clause in
                                    Text("• \(clause)")
                                        .font(.subheadline)
                                        .foregroundStyle(AppTheme.textPrimary)
                                }
                            }
                        }
                    }

                    if !trimmedSynonyms.isEmpty {
                        detailSection(title: I18n.t(locale, "detail_related_words")) {
                            FlowLayout(items: trimmedSynonyms) { synonym in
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

                    if let etymology = normalizedText(currentEntry.aiExpansion?.etymology) {
                        detailSection(title: I18n.t(locale, "detail_etymology_title")) {
                            Text(I18n.t(locale, "modal_etymology", ["value": etymology]))
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }

                    if let anchor = normalizedText(currentEntry.context) {
                        detailSection(title: I18n.t(locale, "modal_memory_anchor")) {
                            Text(anchor)
                        }
                    }

                    if !currentEntry.tags.isEmpty {
                        detailSection(title: I18n.t(locale, "modal_tags")) {
                            FlowLayout(items: currentEntry.tags) { tag in
                                Text(tag)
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
                .padding(.top, 12)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(I18n.t(locale, "detail_more_details"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    if !showSecondaryDetails {
                        let hint = secondaryDetailsHint
                        if !hint.isEmpty {
                            Text(hint)
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                                .lineLimit(1)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .tint(AppTheme.textPrimary)
            .flatCard()
        }

    }

    @ViewBuilder
    private var headerActions: some View {
        HStack(spacing: 8) {
            if onEdit != nil {
                Button {
                    startEditing()
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(width: 34, height: 34)
                        .liquidPill(cornerRadius: 10)
                }
                .buttonStyle(.plain)
            }

            Menu {
                Button {
                    copyWord()
                } label: {
                    Label(I18n.t(locale, "copy_action"), systemImage: "doc.on.doc")
                }

                if onRefreshDetails != nil {
                    Button {
                        confirmRefreshDetails = true
                    } label: {
                        Label(I18n.t(locale, "detail_refresh_action"), systemImage: "arrow.clockwise")
                    }
                    .disabled(isRefreshingDetails)
                }

                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Label(I18n.t(locale, "modal_delete_knot"), systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(width: 34, height: 34)
                    .liquidPill(cornerRadius: 10)
            }
            .buttonStyle(.plain)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(width: 30, height: 30)
                    .liquidPill(cornerRadius: 10)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Edit Mode

    @ViewBuilder
    private var editHeader: some View {
        HStack {
            Button {
                confirmDiscardEdit = true
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(width: 30, height: 30)
                    .liquidPill(cornerRadius: 10)
            }
            .buttonStyle(.plain)

            Spacer()

            Button(I18n.t(locale, "save_changes")) {
                saveEdit()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(AppTheme.onAccent)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(AppTheme.orangeStrong, in: Capsule(style: .continuous))
            .springyButton()
        }
    }

    @ViewBuilder
    private var editForm: some View {
        editBlock(label: I18n.t(locale, "add_word_label")) {
            TextField("", text: $draftWord)
                .font(.title3.weight(.bold))
                .foregroundStyle(AppTheme.orangeStrong)
        }

        editBlock(label: I18n.t(locale, "modal_translation")) {
            TextField("", text: $draftTranslation)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textPrimary)
        }

        editBlock(label: I18n.t(locale, "modal_usage")) {
            TextField("", text: $draftSampleUsage, axis: .vertical)
                .lineLimit(3...)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textPrimary)
            if !draftSampleTranslation.isEmpty {
                Divider().padding(.vertical, 2)
            }
            TextField("", text: $draftSampleTranslation, axis: .vertical)
                .lineLimit(2...)
                .font(.footnote)
                .foregroundStyle(AppTheme.textSecondary)
        }

        editBlock(label: I18n.t(locale, "modal_memory_anchor")) {
            TextField("", text: $draftContext, axis: .vertical)
                .lineLimit(3...)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textPrimary)
        }

        editTagsBlock

        WordGrammarEditorCard(
            language: currentEntry.language,
            locale: locale,
            grammar: $draftGrammar
        )
    }

    @ViewBuilder
    private var editTagsBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(I18n.t(locale, "modal_tags").uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)

            if !draftTags.isEmpty {
                FlowLayout(items: draftTags) { tag in
                    HStack(spacing: 4) {
                        Text(tag)
                            .font(.caption)
                            .foregroundStyle(AppTheme.textPrimary)
                        Button {
                            draftTags.removeAll { $0 == tag }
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
                    .padding(.vertical, 5)
                    .liquidPill(cornerRadius: 999)
                }
            }

            HStack(spacing: 8) {
                TextField(I18n.t(locale, "add_tag_placeholder"), text: $newTagText)
                    .font(.subheadline)
                    .submitLabel(.done)
                    .onSubmit { commitNewTag() }

                if !newTagText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button { commitNewTag() } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(AppTheme.orangeStrong)
                    }
                    .buttonStyle(.plain)
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(.easeInOut(duration: 0.14), value: newTagText.isEmpty)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .flatCard()
    }

    // MARK: - Helpers

    /// Word headline: article/reflexive prefix in lighter secondary style + main word in bold orange.
    private var wordHeadline: Text {
        let prefix = UIHelpers.nounArticlePrefix(currentEntry) ?? UIHelpers.reflexivePronoun(currentEntry)
        let mainWord = UIHelpers.bareWordDisplay(currentEntry)
        if let prefix {
            return Text(prefix + " ")
                .font(.system(size: 26, weight: .light, design: .serif))
                .foregroundColor(AppTheme.textSecondary)
            + Text(mainWord)
                .font(.system(size: 30, weight: .bold, design: .serif))
                .foregroundColor(AppTheme.orangeStrong)
        }
        return Text(mainWord)
            .font(.system(size: 30, weight: .bold, design: .serif))
            .foregroundColor(AppTheme.orangeStrong)
    }

    private func startEditing() {
        draftWord = currentEntry.word
        draftTranslation = currentEntry.translation
        draftSampleUsage = currentEntry.sampleUsage ?? ""
        draftSampleTranslation = currentEntry.sampleUsageTranslation ?? ""
        draftContext = currentEntry.context ?? ""
        draftTags = currentEntry.tags
        draftGrammar = currentEntry.effectiveGrammar ?? WordGrammarInfo()
        newTagText = ""
        isEditing = true
    }

    private func commitNewTag() {
        let tag = newTagText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tag.isEmpty, !draftTags.contains(tag) else {
            newTagText = ""
            return
        }
        draftTags.append(tag)
        newTagText = ""
    }

    private func saveEdit() {
        let draft = WordDraft(
            word: draftWord,
            translation: draftTranslation,
            sampleUsage: draftSampleUsage,
            sampleUsageTranslation: draftSampleTranslation,
            context: draftContext,
            language: currentEntry.language,
            tags: draftTags,
            grammar: draftGrammar
        )
        let updated = WordEntry(
            id: currentEntry.id,
            word: draft.word.trimmingCharacters(in: .whitespacesAndNewlines),
            translation: draft.translation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "..." : draft.translation.trimmingCharacters(in: .whitespacesAndNewlines),
            sampleUsage: emptyToNil(draft.sampleUsage),
            sampleUsageTranslation: emptyToNil(draft.sampleUsageTranslation),
            context: emptyToNil(draft.context),
            language: currentEntry.language,
            createdAt: currentEntry.createdAt,
            tags: draft.tags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty },
            grammar: draft.grammar?.normalized(for: currentEntry.language),
            aiExpansion: currentEntry.aiExpansion
        )
        onEdit?(currentEntry.id, draft)
        currentEntry = updated
        isEditing = false
    }

    private func copyWord() {
        UIPasteboard.general.string = currentEntry.word
        copiedWord = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            await MainActor.run { copiedWord = false }
        }
    }

    private func emptyToNil(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func normalizedText(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    // MARK: - Sub-views

    /// Dictionary-style section: label + content, used inside a grouped flatCard.
    @ViewBuilder
    private func detailSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
            content()
                .font(.system(size: 15, weight: .regular, design: .rounded))
                .lineSpacing(1.5)
                .foregroundStyle(AppTheme.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private func editBlock<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
            content()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .flatCard()
    }

    @ViewBuilder
    private func grammarContent(_ grammar: WordGrammarInfo?) -> some View {
        if let grammar, grammar.hasContent {
            VStack(alignment: .leading, spacing: 12) {
                if let briefHint = normalizedText(grammar.briefHint) {
                    grammarHintBanner(briefHint)
                }

                let primaryItems = primaryGrammarItems(for: grammar)
                if !primaryItems.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(primaryGrammarSectionTitle(for: grammar).uppercased())
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                        grammarItemList(visiblePrimaryGrammarItems(for: grammar))
                        if hiddenPrimaryGrammarCount(for: grammar) > 0 {
                            Button(showExpandedGrammar ? I18n.t(locale, "detail_show_less") : I18n.t(locale, "detail_show_more")) {
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    showExpandedGrammar.toggle()
                                }
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.orangeStrong)
                            .buttonStyle(.plain)
                        }
                    }
                } else if let summary = UIHelpers.wordGrammarSummary(currentEntry, locale: locale) {
                    Text(summary)
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Text(I18n.t(locale, "detail_no_grammar"))
                    .foregroundStyle(AppTheme.textSecondary)

                if onRefreshDetails != nil {
                    Button {
                        confirmRefreshDetails = true
                    } label: {
                        Label(I18n.t(locale, "detail_refresh_action"), systemImage: "arrow.clockwise")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.orangeStrong)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(AppTheme.pageBackground.opacity(0.92))
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .stroke(AppTheme.cardBorder, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(isRefreshingDetails)
                }
            }
        }
    }

    private var secondaryGrammarItems: [GrammarFormItem] {
        guard let grammar = currentEntry.effectiveGrammar else { return [] }
        let formItems = grammarFormItems(for: grammar)
        guard !formItems.isEmpty else { return [] }
        return grammarNoteItems(for: grammar)
    }

    private func primaryGrammarItems(for grammar: WordGrammarInfo) -> [GrammarFormItem] {
        let formItems = grammarFormItems(for: grammar)
        if !formItems.isEmpty {
            return formItems
        }
        return grammarNoteItems(for: grammar)
    }

    private func primaryGrammarSectionTitle(for grammar: WordGrammarInfo) -> String {
        grammarFormItems(for: grammar).isEmpty
            ? I18n.t(locale, "detail_language_notes")
            : I18n.t(locale, "detail_forms")
    }

    private func visiblePrimaryGrammarItems(for grammar: WordGrammarInfo) -> [GrammarFormItem] {
        let items = primaryGrammarItems(for: grammar)
        guard !showExpandedGrammar else { return items }
        return Array(items.prefix(4))
    }

    private func hiddenPrimaryGrammarCount(for grammar: WordGrammarInfo) -> Int {
        max(0, primaryGrammarItems(for: grammar).count - visiblePrimaryGrammarItems(for: grammar).count)
    }

    private func grammarFormItems(for grammar: WordGrammarInfo) -> [GrammarFormItem] {
        guard shouldShowGrammarForms(for: grammar) else { return [] }

        if !grammar.paradigm.isEmpty {
            return grammar.paradigm.compactMap { item in
                let normalized = item.normalized()
                guard let normalized else { return nil }
                return GrammarFormItem(
                    id: "paradigm-\(normalized.id)",
                    label: normalized.label,
                    value: normalized.value
                )
            }
        }

        return UIHelpers.grammarFields(for: grammar.partOfSpeech, language: currentEntry.language)
            .compactMap { field in
                let value = grammar.value(for: field).trimmingCharacters(in: .whitespacesAndNewlines)
                guard !value.isEmpty else { return nil }
                return GrammarFormItem(
                    id: field.rawValue,
                    label: UIHelpers.grammarFieldLabel(field, locale: locale),
                    value: value
                )
            }
    }

    private func grammarNoteItems(for grammar: WordGrammarInfo) -> [GrammarFormItem] {
        return grammar.notes.compactMap { item in
            let normalized = item.normalized()
            guard let normalized else { return nil }
            return GrammarFormItem(
                id: "note-\(normalized.id)",
                label: normalized.label,
                value: normalized.value
            )
        }
    }

    private func shouldShowGrammarForms(for grammar: WordGrammarInfo) -> Bool {
        switch grammar.partOfSpeech {
        case .noun, .verb:
            return true
        default:
            return false
        }
    }

    @ViewBuilder
    private func grammarItemList(_ items: [GrammarFormItem]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                grammarDefinitionRow(item)

                if index < items.count - 1 {
                    Divider()
                        .padding(.leading, 12)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AppTheme.pageBackground.opacity(0.70))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(AppTheme.cardBorder, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func grammarDefinitionRow(_ item: GrammarFormItem) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(item.label.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
                .frame(width: 96, alignment: .leading)
            Text(item.value)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppTheme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private func grammarHintBanner(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "graduationcap.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(AppTheme.orangeStrong)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 4) {
                Text(I18n.t(locale, "detail_quick_note").uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)

                Text(text)
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .lineSpacing(1.5)
                    .foregroundStyle(AppTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AppTheme.pageBackground.opacity(0.72))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(AppTheme.cardBorder, lineWidth: 1)
        )
    }

    private func refreshDetails() async {
        guard let onRefreshDetails, !isRefreshingDetails else { return }
        isRefreshingDetails = true
        defer { isRefreshingDetails = false }

        do {
            let refreshed = try await onRefreshDetails(currentEntry.id)
            currentEntry = refreshed
            if isEditing {
                startEditing()
            }
        } catch {
            refreshErrorMessage = error.localizedDescription
        }
    }
}

private struct GrammarFormItem: Identifiable {
    let id: String
    let label: String
    let value: String
}

private struct FlowLayout<Content: View>: View {
    let items: [String]
    let content: (String) -> Content

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 90), spacing: 8)],
            alignment: .leading,
            spacing: 8
        ) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, rawItem in
                let item = rawItem.trimmingCharacters(in: .whitespacesAndNewlines)
                if !item.isEmpty {
                    content(item)
                }
            }
        }
    }
}
