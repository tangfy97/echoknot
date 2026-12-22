import PhotosUI
import SwiftUI

/// Where a photo comes from.
enum PhotoSource: Identifiable {
    case camera
    case library(PhotosPickerItem)

    var id: String {
        switch self {
        case .camera: "camera"
        case .library: "library"
        }
    }
}

/// Words from a photo of a menu, a sign or a page: the camera or the chosen photo, then its words.
struct PhotoWordsFlow: View {
    let source: PhotoSource
    let language: LearningLanguage

    @Environment(\.dismiss) private var dismiss
    @State private var photo: UIImage?
    @State private var failed = false

    var body: some View {
        if let photo {
            PhotoWordsView(photo: photo, language: language)
        } else if case .camera = source {
            CameraPicker { image in
                if let image { photo = PhotoReader.prepared(image) } else { dismiss() }
            }
            .ignoresSafeArea()
        } else {
            NavigationStack {
                Group {
                    if failed {
                        ContentUnavailableView("This photo can't be opened", systemImage: "photo")
                            .emptyStateStyle()
                    } else {
                        ProgressView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.paper.ignoresSafeArea())
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                }
            }
            .task {
                guard case let .library(item) = source else { return }
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    photo = PhotoReader.prepared(image)
                } else {
                    failed = true
                }
            }
        }
    }
}

/// The photo with its words lit. Those already in the wordbook are marked; a tap on any other
/// offers to add it, with its sentence as where it was met, and its meaning comes in below.
struct PhotoWordsView: View {
    let photo: UIImage
    let language: LearningLanguage

    @Environment(LibraryStore.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var text: PhotoText?
    @State private var failed = false
    @State private var saved: [PhotoText.Token.ID: String] = [:]
    /// Knots added here, by the word they were picked from: AI may have changed their spelling.
    @State private var added: [PhotoText.Token.ID: String] = [:]
    @State private var pickedID: PhotoText.Token.ID?

    private var picked: PhotoText.Token? { text?.tokens.first { $0.id == pickedID } }

    var body: some View {
        NavigationStack {
            PhotoCanvas(image: photo, text: text, saved: saved, picked: pickedID) { id in
                withAnimation(FlowMotion.change) { pickedID = id }
            }
            .ignoresSafeArea()
            .overlay {
                if text == nil, !failed {
                    ProgressView()
                        .controlSize(.large)
                        .padding(20)
                        .background(.regularMaterial, in: .rect(cornerRadius: 20))
                        .accessibilityLabel(Text("Reading the photo"))
                }
            }
            .floatingBar { bar }
            .background(Color.paper.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    // Filled, so it reads over any photo. A toolbar button only takes its text's color
                    // from the text itself.
                    Button { dismiss() } label: { Text("Done").foregroundStyle(Color.onAccent) }
                        .primaryAction()
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { KnotDetailView(knotID: $0) }
        }
        .hostsRequests()
        .task {
            guard text == nil else { return }
            do {
                let text = try await PhotoReader.read(photo, language: language)
                saved = text.saved(in: library.knots)
                withAnimation(FlowMotion.change) { self.text = text }
            } catch {
                withAnimation(FlowMotion.change) { failed = true }
            }
        }
        // A word deleted on its page is no longer marked.
        .onChange(of: library.knots.map(\.id)) { mark() }
        .sensoryFeedback(.selection, trigger: pickedID) { $1 != nil }
        .sensoryFeedback(.success, trigger: added.count)
    }

    @ViewBuilder private var bar: some View {
        Group {
            if let picked {
                if let knot = saved[picked.id].flatMap({ library.knot(id: $0) }) {
                    SavedWordCard(knot: knot)
                } else {
                    NewWordCard(token: picked, language: language) { add($0, from: picked) }
                        .id(picked.id)
                }
            } else if failed || text?.tokens.isEmpty == true {
                Text("No words found")
                    .barLabel()
            } else if text != nil {
                Text("Tap a word")
                    .barLabel()
            }
        }
        .transition(.opacity)
        .padding(.horizontal, Metrics.margin)
        .padding(.bottom, 12)
        .frame(maxWidth: Metrics.readableWidth)
    }

    private func add(_ word: String, from token: PhotoText.Token) -> Knot {
        let knot = library.knot(matching: word, language: language)
            ?? library.addKnot(Knot(word: word, language: language, context: token.sentence))
        withAnimation(FlowMotion.change) {
            added[token.id] = knot.id
            mark()
        }
        return knot
    }

    private func mark() {
        guard let text else { return }
        saved = text.saved(in: library.knots)
            .merging(added.filter { library.knot(id: $0.value) != nil }) { _, added in added }
    }
}

private extension View {
    func barLabel() -> some View {
        font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(Color.card, in: Capsule())
    }

    func wordCard() -> some View {
        padding(Metrics.margin)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentGroup()
            .shadow(color: .black.opacity(0.16), radius: 20, y: 8)
    }
}

/// A word picked in the photo, to correct if it was misread, and add.
private struct NewWordCard: View {
    let token: PhotoText.Token
    let language: LearningLanguage
    let add: (String) -> Knot

    @Environment(AIModel.self) private var ai
    @State private var word: String

    init(token: PhotoText.Token, language: LearningLanguage, add: @escaping (String) -> Knot) {
        self.token = token
        self.language = language
        self.add = add
        _word = State(initialValue: token.word)
    }

    private var trimmed: String { word.split(whereSeparator: \.isWhitespace).joined(separator: " ") }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                TextField("Word", text: $word, prompt: Text(verbatim: ""))
                    .font(.system(.title2, design: .serif).weight(.semibold))
                    .foregroundStyle(Color.ink)
                    .keyboardType(language.usesLatinScript ? .asciiCapable : .default)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(save)
                    .accessibilityLabel(Text("Word"))
                SpeakButton(text: trimmed, language: language, id: "photo:\(token.id)")
                Button(action: save) {
                    Image(systemName: "plus")
                        .font(.body.weight(.bold))
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .frame(width: 30, height: 30)
                }
                .primaryAction()
                .buttonBorderShape(.circle)
                .disabled(trimmed.isEmpty)
                .accessibilityLabel(Text("Add word"))
            }
            if let sentence = token.sentence {
                Highlight.text(sentence, terms: [token.word])
                    .markedWords()
                    .font(.story)
                    .foregroundStyle(Color.muted)
                    .lineLimit(3)
            }
        }
        .wordCard()
    }

    private func save() {
        guard !trimmed.isEmpty else { return }
        ai.fillAfterCapture(knotID: add(trimmed).id)
    }
}

/// A word in the photo that's in the wordbook: its meaning, and the way to its page.
private struct SavedWordCard: View {
    let knot: Knot

    @Environment(AIModel.self) private var ai
    @Environment(\.requestAIConsent) private var requestAIConsent
    @State private var errorMessage: String?

    var body: some View {
        HStack(spacing: 8) {
            NavigationLink(value: knot.id) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(knot.displayWord)
                        .font(.system(.title2, design: .serif).weight(.semibold))
                        .foregroundStyle(Color.ink)
                    if !knot.needsMeaning {
                        Text(knot.translation)
                            .font(.body)
                            .foregroundStyle(Color.muted)
                            .lineLimit(3)
                            .transition(.settle)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Open word"))
            if ai.fillingKnotIDs.contains(knot.id) {
                ProgressView()
                    .frame(width: 44, height: 44)
            } else if knot.needsMeaning {
                Button("Fill with AI", systemImage: "sparkles", action: fill)
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
            }
            SpeakButton(text: knot.displayWord, language: knot.language, id: "photo:\(knot.id)")
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.muted)
                .accessibilityHidden(true)
        }
        .animation(FlowMotion.change, value: knot.translation)
        .wordCard()
        .alert("AI couldn't fill this word", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("Try again", action: fill)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func fill() {
        guard ai.isAllowed else {
            requestAIConsent(fill)
            return
        }
        Task {
            do {
                try await ai.fill(knotID: knot.id, detail: .basic, overwrite: false)
            } catch {
                errorMessage = error.userMessage
            }
        }
    }
}
