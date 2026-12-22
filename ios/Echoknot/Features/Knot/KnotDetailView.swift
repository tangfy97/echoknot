import SwiftUI

struct KnotDetailView: View {
    let knotID: String

    @Environment(LibraryStore.self) private var library
    @Environment(AIModel.self) private var ai
    @Environment(\.requestAIConsent) private var requestAIConsent
    @Environment(\.showPaywall) private var showPaywall
    @Environment(AccountModel.self) private var account
    @Environment(\.dismiss) private var dismiss

    @State private var isEditing = false
    @State private var confirmDelete = false
    @State private var confirmRefill = false
    @State private var errorMessage: String?
    /// The fill that failed, so Try again repeats it.
    @State private var failedFill: (detail: AIDetail, overwrite: Bool)?
    @State private var showFullLimit = false
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        Group {
            if let knot = library.knot(id: knotID) {
                content(knot)
            } else {
                ContentUnavailableView("This knot was deleted", systemImage: "trash")
                    .emptyStateStyle()
            }
        }
        .background(Color.paper.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ knot: Knot) -> some View {
        let isFilling = ai.fillingKnotIDs.contains(knot.id)
        let grammar = knot.grammar?.normalized(for: knot.language)
        let forms = grammar.map { KnotForms.forms(of: $0, language: knot.language, word: knot.word) } ?? []
        let similar = similarWords(knot)
        // One column, most useful first: the word, how it's used, its forms, then everything else.
        return ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header(knot, isFilling: isFilling)

                if let example = knot.example?.nilIfEmpty {
                    section("Example") {
                        VStack(alignment: .leading, spacing: 8) {
                            // At accessibility sizes the button moves under the sentence, which keeps its width.
                            let layout = textSize.isAccessibilitySize
                                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
                            layout {
                                Highlight.text(example, terms: knot.textForms)
                                    .markedWords()
                                    .font(.system(.title3, design: .serif))
                                    .foregroundStyle(Color.ink)
                                    .lineSpacing(3)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                SpeakButton(text: example, language: knot.language, id: "example:\(knot.id)")
                            }
                            if let translation = knot.exampleTranslation?.nilIfEmpty {
                                Text(translation)
                                    .font(.subheadline)
                                    .foregroundStyle(Color.muted)
                            }
                        }
                        .textSelection(.enabled)
                    }
                }

                if !knot.needsMeaning, !knot.hasFullEntry {
                    // Capture fills the basics; the rest is one tap away, when the learner wants it.
                    Button {
                        fill(knot, detail: .full, overwrite: false)
                    } label: {
                        HStack(spacing: 8) {
                            // The spinner takes the symbol's place and size, so nothing moves.
                            Image(systemName: "sparkles")
                                .opacity(isFilling ? 0 : 1)
                                .overlay {
                                    if isFilling { ProgressView().controlSize(.small) }
                                }
                            Text("Add grammar and more")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .secondaryAction()
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .disabled(isFilling)
                    .premiumLock(!account.hasPremium && ai.fullEntriesLeft == 0)
                    .transition(.opacity)

                    // Free learners see how many full entries today still has.
                    if !account.hasPremium, let left = ai.fullEntriesLeft {
                        Text("\(left) of \(AILimits.freeFullEntries) left today")
                            .contentTransition(.numericText(value: Double(left)))
                            .font(.footnote)
                            .foregroundStyle(Color.muted)
                            .monospacedDigit()
                            .frame(maxWidth: .infinity)
                            .padding(.top, -16)
                            .transition(.opacity)
                    }
                }

                if !forms.isEmpty {
                    section("Forms") {
                        FormsGrid(forms: forms)
                    }
                }

                if let grammar, !grammar.briefHint.isEmpty || !grammar.notes.isEmpty {
                    section("Usage") {
                        VStack(alignment: .leading, spacing: 16) {
                            if !grammar.briefHint.isEmpty {
                                Text(grammar.briefHint.typographicQuotes)
                                    .foregroundStyle(Color.ink)
                            }
                            ForEach(Array(grammar.notes.enumerated()), id: \.offset) { _, note in
                                // A note called "Usage" under the Usage title needs no label of its own.
                                if note.label.localizedCaseInsensitiveCompare(String(localized: "Usage")) == .orderedSame
                                    || note.label.localizedCaseInsensitiveCompare("usage") == .orderedSame {
                                    Text(note.value.typographicQuotes)
                                        .foregroundStyle(Color.ink)
                                } else {
                                    FieldBlock(verbatim: KnotForms.sentenceCase(note.label)) {
                                        Text(note.value.typographicQuotes)
                                    }
                                }
                            }
                        }
                        .textSelection(.enabled)
                    }
                }

                if let phrases = knot.details?.exampleClauses, !phrases.isEmpty {
                    section("Phrases") {
                        VStack(alignment: .leading, spacing: 2) {
                            // Every phrase holds the word; marking it each time would be noise.
                            ForEach(Array(phrases.enumerated()), id: \.offset) { index, phrase in
                                let layout = textSize.isAccessibilitySize
                                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
                                layout {
                                    Text(phrase)
                                        .font(.story)
                                        .foregroundStyle(Color.ink)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    SpeakButton(text: phrase, language: knot.language, id: "phrase:\(knot.id):\(index)")
                                }
                            }
                        }
                        .textSelection(.enabled)
                    }
                }

                if !knot.needsMeaning {
                    // Using the word is how it sticks: write it, get it corrected.
                    SentenceCheckSection(knot: knot)
                        .id(knot.id)
                }

                if !similar.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        GroupTitle("Similar words")
                            .padding(.leading, Metrics.margin)
                        FlowLayout(spacing: 8) {
                            // A saved word is a filled chip that opens it; the rest are outlined
                            // chips that add the word, which then fills like any capture.
                            ForEach(similar, id: \.self) { word in
                                if let saved = library.knot(matching: word, language: knot.language) {
                                    NavigationLink(value: saved.id) {
                                        Text(word)
                                            .font(.system(.body, design: .serif))
                                            .foregroundStyle(Color.ink)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 8)
                                            .background(Color.card, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .fixedSize()
                                } else {
                                    Button {
                                        let added = library.addKnot(Knot(word: word, language: knot.language))
                                        ai.fillAfterCapture(knotID: added.id)
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: "plus")
                                                .font(.footnote.weight(.semibold))
                                                .foregroundStyle(Color.clay)
                                            Text(word)
                                                .font(.system(.body, design: .serif))
                                                .foregroundStyle(Color.ink)
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .overlay(Capsule().strokeBorder(Color.hairline))
                                        .contentShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .fixedSize()
                                    .accessibilityLabel(Text("Add \(word)"))
                                }
                            }
                        }
                        .animation(FlowMotion.change, value: similar.map { library.knot(matching: $0, language: knot.language)?.id })
                        .sensoryFeedback(.success, trigger: similar.compactMap { library.knot(matching: $0, language: knot.language)?.id }.count)
                    }
                    .transition(.settle)
                }

                if let etymology = knot.details?.etymology?.nilIfEmpty {
                    section("Origin") {
                        Text(etymology.typographicQuotes)
                            .foregroundStyle(Color.ink)
                            .textSelection(.enabled)
                    }
                }

                if knot.context?.nilIfEmpty != nil || !knot.tags.isEmpty {
                    section("Where you met it") {
                        VStack(alignment: .leading, spacing: 8) {
                            if let context = knot.context?.nilIfEmpty {
                                Text(context)
                                    .font(.story.italic())
                                    .foregroundStyle(Color.ink)
                            }
                            if !knot.tags.isEmpty {
                                Text(knot.tags.map { "#\($0)" }.joined(separator: "  "))
                                    .font(.subheadline)
                                    .foregroundStyle(Color.muted)
                            }
                        }
                    }
                }

                Text("Saved \(knot.createdAt.formatted(date: .long, time: .omitted))")
                    .font(.footnote)
                    .foregroundStyle(Color.muted)
                    .padding(.leading, Metrics.margin)
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 8)
            .padding(.bottom, 32)
            .frame(maxWidth: Metrics.readableWidth)
            .frame(maxWidth: .infinity)
            // When AI's entry lands, new sections settle in and the ones below move down, not jump.
            .animation(FlowMotion.change, value: knot.updatedAt)
            .animation(FlowMotion.change, value: isFilling)
            .animation(FlowMotion.change, value: ai.fullEntriesLeft)
        }
        .background(Color.paper.ignoresSafeArea())
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") { isEditing = true }
            }
            if !knot.needsMeaning {
                ToolbarItem(placement: .secondaryAction) {
                    let card = WordCard(knot: knot)
                    ShareLink(item: card, preview: SharePreview(knot.displayWord, image: card)) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                }
            }
            ToolbarItem(placement: .secondaryAction) {
                Button {
                    if knot.needsMeaning { fill(knot, detail: .full, overwrite: false) } else { confirmRefill = true }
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
                .hostsRequests()
        }
        .confirmationDialog("Delete “\(knot.word)”?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete knot", role: .destructive) {
                library.deleteKnots(ids: [knot.id])
                dismiss()
            }
        }
        .confirmationDialog("Replace this knot's meaning and examples with AI's?", isPresented: $confirmRefill, titleVisibility: .visible) {
            Button("Replace with AI") { fill(knot, detail: .full, overwrite: true) }
        } message: {
            Text("Where you met it and tags stay.")
        }
        .alert("AI couldn't fill this knot", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("Try again") {
                if let failedFill { fill(knot, detail: failedFill.detail, overwrite: failedFill.overwrite) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .alert("No full entries left today", isPresented: $showFullLimit) {
            Button("See Premium") { showPaywall(.fullEntries) }
            Button("OK", role: .cancel) {}
        } message: {
            Text("You can add grammar and more to ^[\(AILimits.freeFullEntries) word](inflect: true) a day. More tomorrow.")
        }
    }

    /// The word as the page's title, on paper: the word, its meaning, and what kind of word it is.
    private func header(_ knot: Knot, isFilling: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(knot.displayWord)
                    .font(.knotTitle)
                    .foregroundStyle(Color.ink)
                    .textSelection(.enabled)
                SpeakButton(text: knot.displayWord, language: knot.language, id: "word:\(knot.id)")
                    .font(.title2)
            }
            if knot.needsMeaning {
                if isFilling {
                    ProgressView()
                        .transition(.opacity)
                } else {
                    Button {
                        fill(knot, detail: .basic, overwrite: false)
                    } label: {
                        Label("Fill with AI", systemImage: "sparkles")
                    }
                    .secondaryAction()
                    .buttonBorderShape(.capsule)
                    .transition(.opacity)
                }
            } else {
                Text(knot.translation)
                    .font(.title2)
                    .foregroundStyle(Color.ink)
                    .textSelection(.enabled)
                    .transition(.settle)
            }
            HStack(spacing: 8) {
                if let partOfSpeech = knot.partOfSpeech {
                    PartOfSpeechLabel(partOfSpeech: partOfSpeech, font: .subheadline)
                    Text(verbatim: "·").accessibilityHidden(true)
                }
                Text(knot.language.displayName)
            }
            .font(.subheadline)
            .foregroundStyle(Color.muted)
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 12)
    }

    /// A titled card.
    private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            GroupTitle(title)
                .padding(.leading, Metrics.margin)
            content()
                .padding(Metrics.margin)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentGroup()
        }
        .transition(.settle)
    }

    /// Similar words, minus the word itself and forms the grammar already shows.
    private func similarWords(_ knot: Knot) -> [String] {
        guard let synonyms = knot.details?.synonyms, !synonyms.isEmpty else { return [] }
        let grammar = knot.grammar?.normalized(for: knot.language)
        var shown: Set<String> = [knot.word.lowercased()]
        if let grammar {
            for field in WordGrammarField.fields(for: grammar.partOfSpeech, language: knot.language) {
                shown.insert(grammar.value(for: field).lowercased())
            }
            grammar.paradigm.forEach { shown.insert($0.value.lowercased()) }
        }
        return synonyms.filter { !shown.contains($0.lowercased()) }
    }

    private func fill(_ knot: Knot, detail: AIDetail, overwrite: Bool) {
        guard ai.isAllowed else {
            requestAIConsent { fill(knot, detail: detail, overwrite: overwrite) }
            return
        }
        if detail == .full, !account.hasPremium, ai.fullEntriesLeft == 0 {
            showPaywall(.fullEntries)
            return
        }
        Task {
            do {
                try await ai.fill(knotID: knot.id, detail: detail, overwrite: overwrite)
            } catch {
                if detail == .full, !account.hasPremium, case .quotaExceeded = error as? AIRequestError {
                    showFullLimit = true
                } else {
                    failedFill = (detail, overwrite)
                    errorMessage = error.userMessage
                }
            }
        }
    }
}

/// A word's forms, from the grammar fields and AI's own table, without repeats.
enum KnotForms {
    static func forms(of grammar: WordGrammarInfo, language: LearningLanguage, word: String) -> [(String, String)] {
        let fields = WordGrammarField.fields(for: grammar.partOfSpeech, language: language)
            .compactMap { field -> (String, String)? in
                let value = grammar.value(for: field).trimmingCharacters(in: .whitespacesAndNewlines)
                return value.isEmpty ? nil : (field.label, value)
            }
        let shownLabels = Set(fields.map { $0.0.lowercased() })
        let shownValues = fields.map(\.1)
        let lowerWord = word.lowercased()
        // The AI's own form table, minus anything already shown: the same form under the same
        // name, a form already listed (with or without its article), or the word itself.
        let paradigm = grammar.paradigm
            .filter { entry in
                let value = entry.value.trimmingCharacters(in: .whitespacesAndNewlines)
                let lower = value.lowercased()
                return !shownLabels.contains(entry.label.lowercased())
                    && !shownValues.contains { value == $0 || value.hasSuffix(" \($0)") }
                    && lower != lowerWord
                    && !lower.hasSuffix(" \(lowerWord)")
            }
            .map { (sentenceCase($0.label), $0.value) }
        return fields + paradigm
    }

    /// AI labels arrive as keys ("usage", "singular"); show them as titles.
    static func sentenceCase(_ label: String) -> String {
        label.prefix(1).uppercased() + label.dropFirst()
    }
}

/// Forms side by side, two to a row: the name small, the form in serif. One column at large sizes.
private struct FormsGrid: View {
    let forms: [(String, String)]
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .topLeading), count: textSize.isAccessibilitySize ? 1 : 2)
        LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
            ForEach(Array(forms.enumerated()), id: \.offset) { _, form in
                VStack(alignment: .leading, spacing: 2) {
                    Text(form.0)
                        .font(.footnote)
                        .foregroundStyle(Color.muted)
                    Text(form.1)
                        .font(.system(.body, design: .serif).weight(.semibold))
                        .foregroundStyle(Color.ink)
                        .textSelection(.enabled)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
    }
}
