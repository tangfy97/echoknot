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
        .background(Color.paper.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ knot: Knot) -> some View {
        let isFilling = ai.fillingKnotIDs.contains(knot.id)
        return List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(knot.displayWord)
                        .font(.knotTitle)
                        .foregroundStyle(Color.ink)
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
                            .secondaryAction()
                            .buttonBorderShape(.capsule)
                            .padding(.vertical, 4)
                        }
                    } else {
                        Text(knot.translation)
                            .font(.title3)
                            .foregroundStyle(Color.ink)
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
                    .foregroundStyle(Color.muted)
                }
                .padding(.bottom, 8)
                // The word is the page's title: it sits on paper, not in a card.
                .listRowBackground(Color.clear)
            }

            if let example = knot.example {
                Section(titled: "Example") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Highlight.attributed(example, terms: [knot.word]))
                            .font(.story)
                            .foregroundStyle(Color.ink)
                        if let translation = knot.exampleTranslation {
                            Text(translation)
                                .font(.subheadline)
                                .foregroundStyle(Color.muted)
                        }
                    }
                    .textSelection(.enabled)
                    .listRowBackground(Color.card)
                }
            }

            if let grammar = knot.grammar?.normalized(for: knot.language) {
                GrammarSection(grammar: grammar, language: knot.language, word: knot.word)
            }

            if let details = knot.details, !details.isEmpty {
                let similar = similarWords(knot, details: details)
                Section(titled: "More") {
                    if !details.exampleClauses.isEmpty {
                        FieldBlock("Phrases") {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(Array(details.exampleClauses.enumerated()), id: \.offset) { _, phrase in
                                    // Every phrase holds the word; marking it each time would be noise.
                                    Text(phrase)
                                        .font(.story)
                                }
                            }
                            .textSelection(.enabled)
                        }
                    }
                    if !similar.isEmpty {
                        FieldBlock("Similar words") {
                            FlowLayout(spacing: 12) {
                                ForEach(similar, id: \.self) { word in
                                    Text(word)
                                        .font(.story)
                                        .fixedSize()
                                }
                            }
                            .textSelection(.enabled)
                        }
                    }
                    if let etymology = details.etymology {
                        FieldBlock("Origin") {
                            Text(etymology)
                                .textSelection(.enabled)
                        }
                    }
                }
                .listRowBackground(Color.card)
            }

            if knot.context != nil || !knot.tags.isEmpty {
                Section(titled: "Where you met it") {
                    if let context = knot.context {
                        Text(context)
                            .font(.story)
                            .foregroundStyle(Color.ink)
                    }
                    if !knot.tags.isEmpty {
                        Text(knot.tags.map { "#\($0)" }.joined(separator: " "))
                            .foregroundStyle(Color.muted)
                    }
                }
                .listRowBackground(Color.card)
            }

            Section {
            } footer: {
                Text("Saved \(knot.createdAt.formatted(date: .long, time: .omitted))")
            }
        }
        .paperBackground()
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

    /// Similar words, minus the word itself and forms the grammar table already shows.
    private func similarWords(_ knot: Knot, details: KnotDetails) -> [String] {
        let grammar = knot.grammar?.normalized(for: knot.language)
        var shown: Set<String> = [knot.word.lowercased()]
        if let grammar {
            for field in WordGrammarField.fields(for: grammar.partOfSpeech, language: knot.language) {
                shown.insert(grammar.value(for: field).lowercased())
            }
            grammar.paradigm.forEach { shown.insert($0.value.lowercased()) }
        }
        return details.synonyms.filter { !shown.contains($0.lowercased()) }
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

    /// AI note labels arrive as keys ("usage"); show them as titles.
    static func sentenceCase(_ label: String) -> String {
        label.prefix(1).uppercased() + label.dropFirst()
    }

    var body: some View {
        if !grammar.headlineInfo.isEmpty || !grammar.briefHint.isEmpty || !forms.isEmpty || !grammar.notes.isEmpty {
            Section(titled: "Grammar") {
                if !grammar.briefHint.isEmpty {
                    Text(grammar.briefHint)
                        .foregroundStyle(Color.ink)
                } else if !grammar.headlineInfo.isEmpty {
                    Text(grammar.headlineInfo)
                        .foregroundStyle(Color.ink)
                }
                ForEach(Array(forms.enumerated()), id: \.offset) { _, form in
                    LabeledContent {
                        Text(form.1)
                            .font(.story)
                            .foregroundStyle(Color.ink)
                            .textSelection(.enabled)
                    } label: {
                        Text(form.0)
                            .foregroundStyle(Color.muted)
                    }
                }
                ForEach(Array(grammar.notes.enumerated()), id: \.offset) { _, note in
                    FieldBlock(verbatim: Self.sentenceCase(note.label)) {
                        Text(note.value)
                    }
                }
            }
            .listRowBackground(Color.card)
        }
    }
}
