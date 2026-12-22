import SwiftUI

/// The learner writes a sentence with the knot's word; AI corrects it and says why. Premium.
struct SentenceCheckSection: View {
    let knot: Knot

    static let maximumLength = 300

    @Environment(LibraryStore.self) private var library
    @Environment(AIModel.self) private var ai
    @Environment(AccountModel.self) private var account
    @Environment(\.showPaywall) private var showPaywall
    @Environment(\.requestAIConsent) private var requestAIConsent
    @State private var sentence = ""
    @State private var checkedSentence = ""
    @State private var result: SentenceCheck?
    @State private var isChecking = false
    @State private var errorMessage: String?
    /// The example "Use as example" replaced, so Undo can put it back.
    @State private var replacedExample: (example: String?, translation: String?)?
    @FocusState private var focused: Bool

    private var trimmed: String { sentence.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GroupTitle("Your sentence")
                .padding(.leading, Metrics.margin)
            VStack(alignment: .leading, spacing: 14) {
                if account.allows(.sentenceCheck) {
                    checker
                } else {
                    // Without Premium there's nothing to type into: one button, and it says why.
                    Button { showPaywall(.sentenceCheck) } label: {
                        Label("Check a sentence", systemImage: "checkmark.bubble")
                    }
                    .secondaryAction()
                    .buttonBorderShape(.capsule)
                    .premiumLock(true)
                }
            }
            .padding(Metrics.margin)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentGroup()
            .animation(FlowMotion.change, value: result)
        }
        .alert("Couldn't check the sentence", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            if ai.checksLeft > 0 {
                Button("Try again", action: check)
                Button("Cancel", role: .cancel) {}
            } else {
                Button("OK", role: .cancel) {}
            }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    @ViewBuilder private var checker: some View {
        TextField(text: $sentence, prompt: Text(verbatim: knot.displayWord), axis: .vertical) {
            Text("Your sentence")
        }
        .font(.system(.body, design: .serif))
        .lineLimit(1...5)
        .keyboardType(knot.language.usesLatinScript ? .asciiCapable : .default)
        .focused($focused)
        .submitLabel(.done)
        // Return checks: the field is several lines tall but a sentence is one.
        .onSubmit(check)
        .onChange(of: sentence) { _, new in
            if new.contains("\n") {
                // Next turn of the run loop: changed in this edit, the field keeps the line.
                Task { @MainActor in
                    sentence = new.replacingOccurrences(of: "\n", with: "")
                    check()
                }
            } else if new.count > Self.maximumLength {
                sentence = String(new.prefix(Self.maximumLength))
            }
        }
        .accessibilityLabel(Text("Your sentence"))
        .inputField(focused: focused)

        Button(action: check) {
            HStack(spacing: 8) {
                // The spinner takes the symbol's place and size, so nothing moves.
                Image(systemName: "checkmark.bubble")
                    .opacity(isChecking ? 0 : 1)
                    .overlay {
                        if isChecking { ProgressView().controlSize(.small) }
                    }
                Text("Check")
            }
        }
        .secondaryAction()
        .buttonBorderShape(.capsule)
        .disabled(trimmed.isEmpty || isChecking || trimmed == checkedSentence)

        if let result {
            feedback(result)
                .transition(.settle)
        }
    }

    @ViewBuilder
    private func feedback(_ result: SentenceCheck) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            switch result.verdict {
            case .correct:
                Label("Natural", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.clay)
            case .fixed:
                corrected(result)
                if !result.changes.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(result.changes, id: \.self) { change in
                            VStack(alignment: .leading, spacing: 3) {
                                changeLine(change)
                                    .textSelection(.enabled)
                                    .accessibilityLabel(Text("Changed “\(change.from)” to “\(change.to)”"))
                                Text(change.why)
                                    .font(.subheadline)
                                    .foregroundStyle(Color.muted)
                                    .textSelection(.enabled)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            case .unclear:
                Label {
                    Text(result.wordNote.isEmpty ? String(localized: "Write a sentence in \(knot.language.displayName) that uses “\(knot.displayWord)”.") : result.wordNote)
                } icon: {
                    Image(systemName: "questionmark.circle")
                }
                .font(.subheadline)
                .foregroundStyle(Color.ink)
            }

            if result.verdict != .unclear, !result.usesWordWell, !result.wordNote.isEmpty {
                Label {
                    Text(result.wordNote)
                } icon: {
                    Image(systemName: "exclamationmark.circle")
                }
                .font(.subheadline)
                .foregroundStyle(Color.ink)
            }

            if result.verdict != .unclear {
                if !result.translation.isEmpty {
                    Text(result.translation)
                        .font(.subheadline)
                        .foregroundStyle(Color.muted)
                        .textSelection(.enabled)
                }
                if knot.example != result.corrected {
                    Button {
                        replacedExample = (knot.example, knot.exampleTranslation)
                        setExample(result.corrected, translation: result.translation.nilIfEmpty)
                    } label: {
                        Label("Use as example", systemImage: "text.badge.checkmark")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.borderless)
                } else if let replacedExample {
                    // The example above changed; this puts the old one back.
                    Button {
                        setExample(replacedExample.example, translation: replacedExample.translation)
                        self.replacedExample = nil
                    } label: {
                        Label("Undo", systemImage: "arrow.uturn.backward")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
    }

    /// The corrected sentence, with what changed marked, and a button to hear it.
    private func corrected(_ result: SentenceCheck) -> some View {
        let marked = result.changes.flatMap { $0.to.components(separatedBy: "...").flatMap { $0.components(separatedBy: "…") } }
        return HStack(alignment: .firstTextBaseline, spacing: 12) {
            Highlight.text(result.corrected, terms: marked)
                .markedWords()
                .font(.system(.title3, design: .serif))
                .foregroundStyle(Color.ink)
                .lineSpacing(3)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            SpeakButton(text: result.corrected, language: knot.language, id: "check:\(knot.id)")
        }
    }

    /// "de restaurant → het restaurant", the old words struck through.
    private func changeLine(_ change: SentenceCheck.Change) -> Text {
        var from = AttributedString(change.from)
        from.strikethroughStyle = .single
        from.foregroundColor = Color.muted
        var to = AttributedString(change.to)
        to.foregroundColor = Color.ink
        to.font = .system(.body, design: .serif).weight(.semibold)
        let arrow = AttributedString(change.from.isEmpty || change.to.isEmpty ? "" : "  →  ")
        return Text(from + arrow + to).font(.system(.body, design: .serif))
    }

    private func setExample(_ example: String?, translation: String?) {
        var updated = knot
        updated.example = example
        updated.exampleTranslation = translation
        library.updateKnot(updated)
    }

    private func check() {
        let text = trimmed
        guard !text.isEmpty, !isChecking else { return }
        guard account.allows(.sentenceCheck) else {
            showPaywall(.sentenceCheck)
            return
        }
        guard ai.isAllowed else {
            requestAIConsent(check)
            return
        }
        guard ai.checksLeft > 0 else {
            errorMessage = String(localized: "You can check \(AILimits.premiumChecks) sentences a day. More tomorrow.")
            return
        }
        focused = false
        isChecking = true
        Task {
            defer { isChecking = false }
            do {
                result = try await ai.check(sentence: text, for: knot)
                checkedSentence = text
                replacedExample = nil
            } catch {
                errorMessage = error.userMessage
            }
        }
    }
}
