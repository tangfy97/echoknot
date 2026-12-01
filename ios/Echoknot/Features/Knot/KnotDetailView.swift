import SwiftUI

struct KnotDetailView: View {
    let knotID: String

    @Environment(LibraryStore.self) private var library
    @Environment(AIModel.self) private var ai
    @Environment(\.requestAIConsent) private var requestAIConsent
    @Environment(\.dismiss) private var dismiss

    @State private var isEditing = false
    @State private var confirmDelete = false
    @State private var confirmRefill = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if let knot = library.knot(id: knotID) {
                content(knot)
            } else {
                ContentUnavailableView("This knot was deleted", systemImage: "trash")
            }
        }
        .background(Palette.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ knot: Knot) -> some View {
        let isFilling = ai.fillingKnotIDs.contains(knot.id)
        return List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(knot.displayWord)
                        .font(.knotTitle)
                        .textSelection(.enabled)
                    if knot.needsMeaning {
                        if isFilling {
                            ProgressView()
                        } else {
                            Button {
                                fill(knot, overwrite: false)
                            } label: {
                                Label("Fill with AI", systemImage: "sparkles")
                            }
                            .buttonStyle(.borderless)
                        }
                    } else {
                        Text(knot.translation)
                            .font(.title3)
                            .textSelection(.enabled)
                    }
                    HStack(spacing: 8) {
                        Text(knot.language.displayName)
                        if let partOfSpeech = knot.partOfSpeech {
                            Text("·").accessibilityHidden(true)
                            PartOfSpeechLabel(partOfSpeech: partOfSpeech)
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondaryText)
                }
                .padding(.vertical, 4)
                .listRowBackground(Palette.surface)
            }

            if let example = knot.example {
                Section("Example") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Highlight.attributed(example, terms: [knot.word]))
                            .font(.story)
                        if let translation = knot.exampleTranslation {
                            Text(translation)
                                .font(.subheadline)
                                .foregroundStyle(Palette.secondaryText)
                        }
                    }
                    .textSelection(.enabled)
                    .listRowBackground(Palette.surface)
                }
            }

            if let grammar = knot.grammar?.normalized(for: knot.language) {
                GrammarSection(grammar: grammar, language: knot.language, word: knot.word)
            }

            if let details = knot.details, !details.isEmpty {
                Section("More") {
                    if !details.exampleClauses.isEmpty {
                        LabeledContent("Phrases") {
                            Text(details.exampleClauses.joined(separator: "\n"))
                                .multilineTextAlignment(.trailing)
                        }
                    }
                    if !details.synonyms.isEmpty {
                        LabeledContent("Similar words", value: details.synonyms.formatted(.list(type: .and, width: .narrow)))
                    }
                    if let etymology = details.etymology {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Origin")
                            Text(etymology)
                                .font(.subheadline)
                                .foregroundStyle(Palette.secondaryText)
                        }
                    }
                }
                .listRowBackground(Palette.surface)
            }

            if knot.context != nil || !knot.tags.isEmpty {
                Section("Where you met it") {
                    if let context = knot.context {
                        Text(context)
                    }
                    if !knot.tags.isEmpty {
                        Text(knot.tags.map { "#\($0)" }.joined(separator: " "))
                            .foregroundStyle(Palette.secondaryText)
                    }
                }
                .listRowBackground(Palette.surface)
            }

            Section {
            } footer: {
                Text("Saved \(knot.createdAt.formatted(date: .long, time: .omitted))")
            }
        }
        .libraryBackground()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") { isEditing = true }
            }
            ToolbarItem(placement: .secondaryAction) {
                Button {
                    if knot.needsMeaning { fill(knot, overwrite: false) } else { confirmRefill = true }
                } label: {
                    Label("Refill with AI", systemImage: "sparkles")
                }
                .disabled(isFilling)
            }
            ToolbarItem(placement: .secondaryAction) {
                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
        .sheet(isPresented: $isEditing) {
            KnotEditorView(mode: .edit(knot))
        }
        .confirmationDialog("Delete “\(knot.word)”?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete knot", role: .destructive) {
                library.deleteKnots(ids: [knot.id])
                dismiss()
            }
        }
        .confirmationDialog("Replace this knot's meaning and examples with AI's?", isPresented: $confirmRefill, titleVisibility: .visible) {
            Button("Replace with AI") { fill(knot, overwrite: true) }
        } message: {
            Text("Your anchor and tags stay.")
        }
        .alert("AI couldn't fill this knot", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func fill(_ knot: Knot, overwrite: Bool) {
        guard ai.isAllowed else {
            requestAIConsent()
            return
        }
        Task {
            do {
                try await ai.fill(knotID: knot.id, overwrite: overwrite)
            } catch {
                errorMessage = error.userMessage
            }
        }
    }
}

/// Part-of-speech summary, forms and usage notes.
struct GrammarSection: View {
    let grammar: WordGrammarInfo
    let language: LearningLanguage
    /// The knot's word, so the form table doesn't repeat it.
    var word: String = ""

    private var forms: [(String, String)] {
        let fields = WordGrammarField.fields(for: grammar.partOfSpeech, language: language)
            .compactMap { field -> (String, String)? in
                let value = grammar.value(for: field).trimmingCharacters(in: .whitespacesAndNewlines)
                return value.isEmpty ? nil : (field.label, value)
            }
        let shownLabels = Set(fields.map { $0.0.lowercased() })
        let shownValues = fields.map(\.1)
        // The AI's own form table, minus anything already shown: the same form under the same
        // name, a form already listed (with or without its article), or the word itself.
        let paradigm = grammar.paradigm
            .filter { entry in
                let value = entry.value.trimmingCharacters(in: .whitespacesAndNewlines)
                return !shownLabels.contains(entry.label.lowercased())
                    && !shownValues.contains { value == $0 || value.hasSuffix(" \($0)") }
                    && value != word
                    && !value.hasSuffix(" \(word)")
            }
            .map { ($0.label, $0.value) }
        return fields + paradigm
    }

    var body: some View {
        if !grammar.headlineInfo.isEmpty || !grammar.briefHint.isEmpty || !forms.isEmpty || !grammar.notes.isEmpty {
            Section("Grammar") {
                if !grammar.briefHint.isEmpty {
                    Text(grammar.briefHint)
                } else if !grammar.headlineInfo.isEmpty {
                    Text(grammar.headlineInfo)
                }
                ForEach(Array(forms.enumerated()), id: \.offset) { _, form in
                    LabeledContent(form.0, value: form.1)
                }
                ForEach(Array(grammar.notes.enumerated()), id: \.offset) { _, note in
                    LabeledContent(note.label, value: note.value)
                }
            }
            .listRowBackground(Palette.surface)
        }
    }
}
