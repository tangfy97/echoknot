import SwiftUI

/// A story's words again, each in a new sentence with the word left out: recall it, then check.
struct PracticeView: View {
    let echo: Echo

    @Environment(AIModel.self) private var ai
    @Environment(\.dismiss) private var dismiss
    @State private var answers: [String] = []
    @State private var checked = false
    @State private var isWriting = false
    /// Why the first exercises couldn't be written; the page shows it in their place.
    @State private var errorMessage: String?
    /// Why new sentences couldn't be written; the current ones stay.
    @State private var refreshError: String?
    @FocusState private var focused: Int?

    private var items: [PracticeItem] { ai.practiceByEchoID[echo.id] ?? [] }

    var body: some View {
        NavigationStack {
            Group {
                if !items.isEmpty {
                    exercises
                } else if let errorMessage {
                    ContentUnavailableView {
                        Label("Couldn't write the practice", systemImage: "exclamationmark.bubble")
                    } description: {
                        Text(errorMessage)
                    } actions: {
                        Button("Try again", action: write)
                            .secondaryAction()
                            .buttonBorderShape(.capsule)
                    }
                    .emptyStateStyle()
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle("Practice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Couldn't write new sentences", isPresented: Binding(get: { refreshError != nil }, set: { if !$0 { refreshError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(refreshError ?? "")
            }
        }
        .task {
            if items.isEmpty { write() } else { start() }
        }
    }

    private var exercises: some View {
        List {
            ForEach(Array(items.enumerated()), id: \.element) { index, item in
                Section {
                    exercise(item, index: index)
                        .listRowBackground(Color.card)
                }
            }
        }
        .paperBackground()
            .groupedMargins()
        .scrollDismissesKeyboard(.interactively)
        .floatingBar {
            ActionBar {
                if checked {
                    Button(action: write) {
                        if isWriting {
                            ProgressView().tint(Color.onAccent)
                        } else {
                            Label("New sentences", systemImage: "arrow.clockwise")
                        }
                    }
                    .disabled(isWriting)
                } else {
                    Button("Check", action: check)
                }
            }
        }
    }

    private func exercise(_ item: PracticeItem, index: Int) -> some View {
        let typed = index < answers.count ? answers[index] : ""
        let grade = PracticeGrade.grade(typed, answer: item.answer)
        return VStack(alignment: .leading, spacing: 12) {
            sentence(item, typed: typed)
                .font(.system(.title3, design: .serif))
                .foregroundStyle(Color.ink)
                .lineSpacing(3)
                .accessibilityLabel(checked ? Text(item.completed) : Text(item.sentence.replacingOccurrences(of: PracticeItem.blank, with: "…")))

            Text(item.hint)
                .font(.subheadline)
                .foregroundStyle(Color.muted)

            if checked {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    result(grade, typed: typed)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    SpeakButton(text: item.completed, language: echo.language, id: "practice:\(item.sentence)")
                }
                .transition(.settle)
            } else if index < answers.count {
                TextField(text: $answers[index], prompt: Text(verbatim: "")) {
                    Text("Answer")
                }
                .font(.system(.body, design: .serif))
                .keyboardType(echo.language.usesLatinScript ? .asciiCapable : .default)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(index == items.count - 1 ? .done : .next)
                .focused($focused, equals: index)
                .onSubmit {
                    if index + 1 < items.count { focused = index + 1 } else { check() }
                }
                .inputField(focused: focused == index)
            }
        }
        .padding(.vertical, 8)
        .animation(FlowMotion.change, value: checked)
    }

    /// The sentence with the blank showing what's typed, or the answer once checked.
    private func sentence(_ item: PracticeItem, typed: String) -> Text {
        let (before, after) = item.parts
        let trimmed = typed.trimmingCharacters(in: .whitespaces)
        let filler = checked ? item.answer : (trimmed.isEmpty ? "\u{2007}\u{2007}\u{2007}\u{2007}\u{2007}" : trimmed)
        var blank = AttributedString(filler)
        blank.backgroundColor = Color.highlight
        blank.foregroundColor = Color.highlightInk
        if checked { blank.font = .system(.title3, design: .serif).weight(.semibold) }
        return Text(AttributedString(before) + blank + AttributedString(after))
    }

    @ViewBuilder
    private func result(_ grade: PracticeGrade, typed: String) -> some View {
        let given = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        switch grade {
        case .right:
            Label("Right", systemImage: "checkmark.circle.fill")
                .foregroundStyle(Color.clay)
                .font(.subheadline.weight(.semibold))
        case .close:
            Label("Almost: you wrote “\(given)”", systemImage: "circle.lefthalf.filled")
                .foregroundStyle(Color.ink)
                .font(.subheadline)
        case .wrong:
            Label(given.isEmpty ? "No answer" : "You wrote “\(given)”", systemImage: "xmark.circle")
                .foregroundStyle(Color.muted)
                .font(.subheadline)
        }
    }

    private func start() {
        answers = Array(repeating: "", count: items.count)
        checked = false
        focused = 0
    }

    private func check() {
        focused = nil
        withAnimation(FlowMotion.change) { checked = true }
    }

    private func write() {
        guard ai.practiceLeft > 0 else {
            fail(String(localized: "You can practice \(AILimits.premiumPractice) times a day. More tomorrow."))
            return
        }
        errorMessage = nil
        isWriting = true
        Task {
            defer { isWriting = false }
            do {
                try await ai.writePractice(for: echo)
                start()
            } catch {
                fail(error.userMessage)
            }
        }
    }

    private func fail(_ message: String) {
        if items.isEmpty { errorMessage = message } else { refreshError = message }
    }
}
