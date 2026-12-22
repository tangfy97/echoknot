import SwiftUI

/// Capture a new knot or edit one. In Capture, Save is enough: AI fills an empty meaning after
/// saving. "Fill with AI" fills the form first, for checking before saving.
struct KnotEditorView: View {
    enum Mode {
        case create
        case edit(Knot)
    }

    let mode: Mode

    @Environment(LibraryStore.self) private var library
    @Environment(AIModel.self) private var ai
    @Environment(\.requestAIConsent) private var requestAIConsent
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Knot
    @State private var tagsText: String
    @State private var isFilling = false
    @State private var showGrammar: Bool
    @State private var errorMessage: String?
    @State private var confirmDiscard = false
    /// The knot and tags as the sheet opened, to tell whether anything would be lost on Cancel.
    @State private var original: Knot
    @State private var originalTags: String
    @FocusState private var wordFocused: Bool

    init(mode: Mode, language: LearningLanguage? = nil) {
        self.mode = mode
        let knot: Knot
        switch mode {
        case .create:
            knot = Knot(word: "", language: language ?? .dutch)
        case let .edit(existing):
            knot = existing
        }
        _draft = State(initialValue: knot)
        _original = State(initialValue: knot)
        _tagsText = State(initialValue: knot.tags.joined(separator: ", "))
        _originalTags = State(initialValue: knot.tags.joined(separator: ", "))
        _showGrammar = State(initialValue: knot.grammar?.hasContent == true)
    }

    private var isCreating: Bool {
        if case .create = mode { return true }
        return false
    }

    private var trimmedWord: String { draft.word.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The knot this word already is, so a capture never makes a twin.
    private var twin: Knot? { isCreating ? library.knot(matching: trimmedWord, language: draft.language) : nil }

    private var hasChanges: Bool { draft != original || tagsText != originalTags }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledField("Word") {
                        TextField("Word", text: $draft.word, prompt: Text(verbatim: ""))
                            .font(.knotWord)
                            .keyboardType(draft.language.usesLatinScript ? .asciiCapable : .default)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($wordFocused)
                            .submitLabel(isCreating ? .done : .next)
                            .onSubmit { if isCreating { save() } }
                    }
                    if isCreating {
                        Picker("Language", selection: $draft.language) {
                            ForEach(LearningLanguage.choices(including: draft.language)) { Text($0.displayName).tag($0) }
                        }
                    }
                } footer: {
                    if let twin {
                        Text("Already saved: \(twin.displayWord), \(twin.needsMeaning ? "…" : twin.translation)")
                            .foregroundStyle(Color.muted)
                    }
                }
                .listRowBackground(Color.card)

                Section {
                    LabeledField("Meaning") {
                        TextField("Meaning", text: $draft.translation, prompt: Text(verbatim: ""), axis: .vertical)
                    }
                    LabeledField("Example sentence") {
                        TextField("Example sentence", text: optional(\.example), prompt: Text(verbatim: ""), axis: .vertical)
                            .keyboardType(draft.language.usesLatinScript ? .asciiCapable : .default)
                    }
                    LabeledField("Example translation") {
                        TextField("Example translation", text: optional(\.exampleTranslation), prompt: Text(verbatim: ""), axis: .vertical)
                    }
                } footer: {
                    if isCreating && draft.needsMeaning && ai.isAllowed {
                        Text("Leave these empty and AI fills them after you save.")
                            .foregroundStyle(Color.muted)
                    }
                }
                .listRowBackground(Color.card)

                Section {
                    Button {
                        fillWithAI()
                    } label: {
                        if isFilling {
                            HStack {
                                ProgressView()
                                Text("Filling in…")
                            }
                        } else {
                            Label("Fill with AI", systemImage: "sparkles")
                        }
                    }
                    .disabled(trimmedWord.isEmpty || isFilling)
                } footer: {
                    if ai.isAllowed, ai.fillsLeft <= 5 {
                        Text("^[\(ai.fillsLeft) AI fill](inflect: true) left today")
                            .foregroundStyle(Color.muted)
                    }
                }
                .listRowBackground(Color.card)

                Section(titled: "Where you met it") {
                    TextField("Where you met it", text: optional(\.context), prompt: Text("A podcast, a menu, a friend…"), axis: .vertical)
                        .accessibilityLabel(Text("Where you met it"))
                    LabeledField("Tags") {
                        TextField("Tags", text: $tagsText, prompt: Text("Separated by commas"))
                            .textInputAutocapitalization(.never)
                    }
                }
                .listRowBackground(Color.card)

                Section {
                    DisclosureGroup("Grammar", isExpanded: $showGrammar) {
                        GrammarEditor(grammar: grammarBinding, language: draft.language)
                    }
                }
                .listRowBackground(Color.card)
            }
            .paperBackground()
            .groupedMargins()
            .navigationTitle(isCreating ? "New knot" : "Edit knot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if hasChanges { confirmDiscard = true } else { dismiss() }
                    }
                    .confirmationDialog("Discard changes?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                        Button("Discard changes", role: .destructive) { dismiss() }
                        Button("Keep editing", role: .cancel) {}
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(trimmedWord.isEmpty || twin != nil)
                }
            }
            // A swipe down would drop the edits without asking; Cancel asks.
            .interactiveDismissDisabled(hasChanges)
            .alert("AI couldn't fill this word", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("Try again", action: fillWithAI)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .onAppear {
                if isCreating {
                    draft.language = library.preferences.learningLanguage
                    original.language = draft.language
                    wordFocused = true
                }
            }
        }
    }

    private func optional(_ keyPath: WritableKeyPath<Knot, String?>) -> Binding<String> {
        Binding(
            get: { draft[keyPath: keyPath] ?? "" },
            set: { draft[keyPath: keyPath] = $0.isEmpty ? nil : $0 }
        )
    }

    private var grammarBinding: Binding<WordGrammarInfo> {
        Binding(
            get: { draft.grammar ?? WordGrammarInfo() },
            set: { draft.grammar = $0 }
        )
    }

    private func fillWithAI() {
        guard ai.isAllowed else {
            requestAIConsent(fillWithAI)
            return
        }
        isFilling = true
        Task {
            defer { isFilling = false }
            do {
                let result = try await ai.lookUp(word: trimmedWord, language: draft.language)
                draft.apply(result, overwrite: false)
                if draft.grammar?.hasContent == true { showGrammar = true }
            } catch {
                errorMessage = error.userMessage
            }
        }
    }

    private func save() {
        guard !trimmedWord.isEmpty, twin == nil else { return }
        var knot = draft
        knot.word = trimmedWord
        knot.translation = knot.translation.trimmingCharacters(in: .whitespacesAndNewlines)
        knot.example = knot.example?.nilIfEmpty
        knot.exampleTranslation = knot.exampleTranslation?.nilIfEmpty
        knot.context = knot.context?.nilIfEmpty
        knot.tags = tagsText.split(separator: ",").compactMap { String($0).nilIfEmpty }
        knot.grammar = knot.grammar?.normalized(for: knot.language)

        switch mode {
        case .create:
            let saved = library.addKnot(knot)
            ai.fillAfterCapture(knotID: saved.id)
        case .edit:
            library.updateKnot(knot)
        }
        dismiss()
    }
}

/// Part of speech, article and the forms that matter for it.
struct GrammarEditor: View {
    @Binding var grammar: WordGrammarInfo
    let language: LearningLanguage

    var body: some View {
        Picker("Part of speech", selection: $grammar.partOfSpeech) {
            Text("Not set").tag(WordPartOfSpeech?.none)
            ForEach(WordPartOfSpeech.allCases, id: \.self) { Text($0.label).tag(Optional($0)) }
        }

        if grammar.partOfSpeech == .noun {
            if language.articles.isEmpty {
                LabeledField("Article") {
                    TextField("Article", text: $grammar.article, prompt: Text(verbatim: ""))
                        .textInputAutocapitalization(.never)
                }
            } else {
                Picker("Article", selection: $grammar.article) {
                    Text("Not set").tag("")
                    ForEach(language.articles, id: \.self) { Text($0).tag($0) }
                }
            }
        }

        ForEach(WordGrammarField.fields(for: grammar.partOfSpeech, language: language), id: \.self) { field in
            LabeledField(verbatim: field.label) {
                TextField(field.label, text: Binding(
                    get: { grammar.value(for: field) },
                    set: { grammar.setValue($0, for: field) }
                ), prompt: Text(verbatim: ""))
                .textInputAutocapitalization(.never)
            }
        }

        LabeledField("Usage note") {
            TextField("Usage note", text: $grammar.briefHint, prompt: Text(verbatim: ""), axis: .vertical)
        }
    }
}
