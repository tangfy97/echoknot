import SwiftUI

struct KnotDetailSheet: View {
    let entry: WordEntry
    let locale: AppLocale
    let onDelete: (String) -> Void
    var onEdit: ((String, WordDraft) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    @State private var isEditing = false
    @State private var copiedWord = false

    // Edit-mode draft fields
    @State private var draftWord = ""
    @State private var draftTranslation = ""
    @State private var draftSampleUsage = ""
    @State private var draftSampleTranslation = ""
    @State private var draftContext = ""
    @State private var draftTags: [String] = []
    @State private var newTagText = ""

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

    // MARK: - View Mode

    @ViewBuilder
    private var viewHeader: some View {
        HStack(alignment: .top) {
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
            Spacer(minLength: 10)
            HStack(spacing: 8) {
                Button {
                    UIPasteboard.general.string = entry.word
                    copiedWord = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copiedWord = false
                    }
                } label: {
                    Image(systemName: copiedWord ? "checkmark.circle.fill" : "doc.on.doc.fill")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(copiedWord ? AppTheme.orange : AppTheme.textSecondary)
                        .animation(.easeInOut(duration: 0.18), value: copiedWord)
                }
                .buttonStyle(.plain)

                if onEdit != nil {
                    Button(I18n.t(locale, "edit_knot")) {
                        startEditing()
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .liquidPill(cornerRadius: 10)
                    .buttonStyle(.plain)
                }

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
    }

    @ViewBuilder
    private var viewContent: some View {
        // Single meta line replacing the two side-by-side Language/Date mini-cards
        Text(
            "\(UIHelpers.learningLanguageLabel(entry.language, locale: locale))  ·  \(UIHelpers.formatDate(entry.createdAt, locale: locale)),  \(UIHelpers.formatTime(entry.createdAt, locale: locale))"
        )
        .font(.caption)
        .foregroundStyle(AppTheme.textSecondary)

        // All detail content in one flatCard with internal dividers — dictionary-entry style
        VStack(alignment: .leading, spacing: 0) {
            if !entry.tags.isEmpty {
                detailSection(title: I18n.t(locale, "modal_tags")) {
                    FlowLayout(items: entry.tags) { tag in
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
                Divider().opacity(0.45)
            }

            detailSection(title: I18n.t(locale, "modal_usage")) {
                if let sample = entry.sampleUsage, !sample.isEmpty {
                    Text(UIHelpers.highlightedSampleSentence(sample, knot: entry.word))
                } else {
                    Text(I18n.t(locale, "modal_no_sample"))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                if let sampleTranslation = entry.sampleUsageTranslation, !sampleTranslation.isEmpty {
                    Text(sampleTranslation)
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            Divider().opacity(0.45)

            detailSection(title: I18n.t(locale, "modal_memory_anchor")) {
                let anchor = entry.context?.isEmpty == false ? entry.context! : nil
                if let anchor {
                    Text(anchor)
                } else {
                    Text(I18n.t(locale, "modal_no_anchor"))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            if let expansion = entry.aiExpansion {
                Divider().opacity(0.45)
                detailSection(title: I18n.t(locale, "modal_ai_context")) {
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
        }
        .flatCard()

        Button(role: .destructive) {
            confirmDelete = true
        } label: {
            Text(I18n.t(locale, "modal_delete_knot"))
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.red.opacity(0.80), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Edit Mode

    @ViewBuilder
    private var editHeader: some View {
        HStack {
            Button {
                isEditing = false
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
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(AppTheme.orange, in: Capsule(style: .continuous))
            .springyButton()
        }
    }

    @ViewBuilder
    private var editForm: some View {
        editBlock(label: I18n.t(locale, "add_word_label")) {
            TextField("", text: $draftWord)
                .font(.title3.weight(.bold))
                .foregroundStyle(AppTheme.orange)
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
                            .foregroundStyle(AppTheme.orange)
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

    private func startEditing() {
        draftWord = entry.word
        draftTranslation = entry.translation
        draftSampleUsage = entry.sampleUsage ?? ""
        draftSampleTranslation = entry.sampleUsageTranslation ?? ""
        draftContext = entry.context ?? ""
        draftTags = entry.tags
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
            language: entry.language,
            tags: draftTags
        )
        onEdit?(entry.id, draft)
        isEditing = false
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
                .font(.subheadline)
                .foregroundStyle(AppTheme.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12)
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
