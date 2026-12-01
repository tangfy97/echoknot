import SwiftUI

/// Pick a few knots, get a short story that uses them.
struct EchoView: View {
    static let minimumWords = 3
    static let maximumWords = 8

    @Environment(LibraryStore.self) private var library
    @Environment(AIModel.self) private var ai
    @Environment(\.openCapture) private var openCapture
    @Environment(\.requestAIConsent) private var requestAIConsent

    @State private var chosenIDs: [String] = []
    @State private var showPicker = false
    @State private var isWriting = false
    @State private var errorMessage: String?
    @State private var showLimitAlert = false
    @State private var echoToDelete: Echo?

    private var chosen: [Knot] { chosenIDs.compactMap { library.knot(id: $0) } }

    /// The language of the chosen words, or the learning language when none are chosen.
    private var language: LearningLanguage { chosen.first?.language ?? library.preferences.learningLanguage }

    private var candidates: [Knot] { library.knots.filter { $0.language == language } }

    private var latest: Echo? { library.echoes.first }

    /// A story needs 3 knots in one language; until some language has that, there's nothing to do here.
    private var hasEnoughWords: Bool {
        Dictionary(grouping: library.knots, by: \.language).values.contains { $0.count >= Self.minimumWords }
    }

    var body: some View {
        NavigationStack {
            Group {
                if !hasEnoughWords {
                    ContentUnavailableView {
                        Label("Save a few more words", systemImage: "quote.bubble")
                    } description: {
                        Text("A story needs at least 3 knots in one language.")
                    } actions: {
                        Button("Capture a word", action: openCapture)
                            .buttonStyle(.primary)
                            .frame(maxWidth: 280)
                    }
                    .background(Palette.background.ignoresSafeArea())
                } else {
                    list
                }
            }
            .navigationTitle("Echo")
            .navigationDestination(for: Echo.ID.self) { id in
                EchoDetailView(echoID: id)
            }
            .onAppear(perform: chooseDefaultWords)
            .onChange(of: library.knots.map(\.id)) { _, ids in
                chosenIDs.removeAll { !ids.contains($0) }
            }
            .sheet(isPresented: $showPicker) {
                WordPickerView(selection: $chosenIDs, maximum: Self.maximumWords)
            }
            .alert("No stories left today", isPresented: $showLimitAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("You can write ^[\(ai.storyLimit) story](inflect: true) a day. More tomorrow.")
            }
            .alert("Couldn't write the story", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .confirmationDialog("Delete this story?", isPresented: Binding(get: { echoToDelete != nil }, set: { if !$0 { echoToDelete = nil } }), titleVisibility: .visible, presenting: echoToDelete) { echo in
                Button("Delete story", role: .destructive) { library.deleteEchoes(ids: [echo.id]) }
            }
        }
    }

    private var list: some View {
        List {
            Section {
                FlowLayout(spacing: 8) {
                    ForEach(chosen) { knot in
                        WordChip(word: knot.word) {
                            chosenIDs.removeAll { $0 == knot.id }
                        }
                    }
                    Button {
                        showPicker = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                                .accessibilityHidden(true)
                            Text(chosen.isEmpty ? "Choose words" : "Change")
                        }
                        .font(.subheadline.weight(.medium))
                        .fixedSize()
                        .padding(.horizontal, 12)
                        .frame(minHeight: 36)
                        .overlay(Capsule().strokeBorder(.tint, lineWidth: 1))
                    }
                    .buttonStyle(.borderless)
                }
                .padding(.vertical, 6)
                .listRowBackground(Palette.surface)
            } header: {
                Text("\(chosen.count) of \(Self.maximumWords) words")
            } footer: {
                if chosen.count < Self.minimumWords {
                    Text("Choose at least 3.")
                }
            }

            if let latest {
                Section("Latest story") {
                    StoryCard(echo: latest)
                        .listRowBackground(Palette.surface)
                }
            }

            let earlier = library.echoes.dropFirst()
            if !earlier.isEmpty {
                Section("Earlier stories") {
                    ForEach(Array(earlier)) { echo in
                        NavigationLink(value: echo.id) {
                            EchoRow(echo: echo)
                        }
                        .listRowBackground(Palette.surface)
                        .swipeActions {
                            Button(role: .destructive) {
                                echoToDelete = echo
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
        .libraryBackground()
        .safeAreaInset(edge: .bottom) {
            BottomAction {
                VStack(spacing: 6) {
                    Button(action: write) {
                        if isWriting {
                            HStack(spacing: 8) {
                                ProgressView().tint(Palette.onAccent)
                                Text("Writing…")
                            }
                        } else {
                            Label("Write a story", systemImage: "sparkles")
                        }
                    }
                    .buttonStyle(.primary)
                    .disabled(isWriting || chosen.count < Self.minimumWords)

                    if ai.isAllowed, ai.storiesLeft <= 3 {
                        Text("^[\(ai.storiesLeft) story](inflect: true) left today")
                            .font(.footnote)
                            .foregroundStyle(Palette.secondaryText)
                    }
                }
            }
        }
    }

    private func chooseDefaultWords() {
        guard chosenIDs.isEmpty else { return }
        chosenIDs = library.knots
            .filter { $0.language == library.preferences.learningLanguage && !$0.needsMeaning }
            .prefix(5)
            .map(\.id)
    }

    private func write() {
        guard ai.isAllowed else {
            requestAIConsent()
            return
        }
        guard ai.storiesLeft > 0 else {
            showLimitAlert = true
            return
        }
        isWriting = true
        Task {
            defer { isWriting = false }
            do {
                _ = try await ai.writeStory(from: chosen)
            } catch {
                if case .quotaExceeded = error as? AIRequestError {
                    showLimitAlert = true
                } else {
                    errorMessage = error.userMessage
                }
            }
        }
    }
}

private struct WordChip: View {
    let word: String
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Text(word)
                .font(.subheadline.weight(.medium))
                .fixedSize()
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .frame(minWidth: 24, minHeight: 24)
                    .contentShape(.rect)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Remove \(word)")
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .frame(minHeight: 36)
        .background(Palette.highlight, in: .capsule)
        .foregroundStyle(Palette.highlightText)
    }
}

/// A story with its words marked, a translation to reveal, and actions.
struct StoryCard: View {
    let echo: Echo

    @Environment(LibraryStore.self) private var library
    @State private var showTranslation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(Highlight.attributed(echo.story, terms: echo.words))
                .font(.story)
                .lineSpacing(4)
                .textSelection(.enabled)

            if !echo.translation.isEmpty {
                DisclosureGroup("Translation", isExpanded: $showTranslation) {
                    Text(echo.translation)
                        .font(.subheadline)
                        .foregroundStyle(Palette.secondaryText)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)
                }
                .font(.subheadline.weight(.medium))
            }

            HStack(spacing: 20) {
                Button {
                    library.setFavorite(!echo.isFavorite, echoID: echo.id)
                } label: {
                    Label(echo.isFavorite ? "Unfavorite" : "Favorite", systemImage: echo.isFavorite ? "heart.fill" : "heart")
                }
                ShareLink(item: echo.translation.isEmpty ? echo.story : "\(echo.story)\n\n\(echo.translation)") {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                Spacer()
            }
            .labelStyle(.iconOnly)
            .font(.title3)
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 6)
    }
}

private struct EchoRow: View {
    let echo: Echo

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(echo.story)
                .font(.story)
                .lineLimit(2)
            HStack(spacing: 6) {
                if echo.isFavorite {
                    Image(systemName: "heart.fill")
                        .foregroundStyle(.tint)
                        .accessibilityLabel("Favorite")
                }
                Text(echo.createdAt.formatted(date: .abbreviated, time: .omitted))
            }
            .font(.caption)
            .foregroundStyle(Palette.secondaryText)
        }
        .padding(.vertical, 2)
    }
}

struct EchoDetailView: View {
    let echoID: String

    @Environment(LibraryStore.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false

    var body: some View {
        Group {
            if let echo = library.echoes.first(where: { $0.id == echoID }) {
                List {
                    Section {
                        StoryCard(echo: echo)
                            .listRowBackground(Palette.surface)
                    } footer: {
                        Text(echo.createdAt.formatted(date: .long, time: .shortened))
                    }
                }
                .libraryBackground()
                .toolbar {
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
                .confirmationDialog("Delete this story?", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("Delete story", role: .destructive) {
                        library.deleteEchoes(ids: [echo.id])
                        dismiss()
                    }
                }
            } else {
                ContentUnavailableView("This story was deleted", systemImage: "trash")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Choose up to `maximum` knots in one language.
struct WordPickerView: View {
    @Binding var selection: [String]
    let maximum: Int

    @Environment(LibraryStore.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var language: LearningLanguage = .dutch

    private var languagesInUse: [LearningLanguage] {
        LearningLanguage.allCases.filter { language in library.knots.contains { $0.language == language } }
    }

    private var knots: [Knot] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return library.knots.filter {
            $0.language == language
                && (trimmed.isEmpty || $0.word.localizedStandardContains(trimmed) || $0.translation.localizedStandardContains(trimmed))
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if languagesInUse.count > 1 {
                    Picker("Language", selection: $language) {
                        ForEach(languagesInUse) { Text($0.displayName).tag($0) }
                    }
                    .listRowBackground(Palette.surface)
                }
                Section {
                    ForEach(knots) { knot in
                        let isSelected = selection.contains(knot.id)
                        Button {
                            toggle(knot)
                        } label: {
                            HStack {
                                KnotRow(knot: knot)
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(Palette.secondaryText))
                            }
                        }
                        .foregroundStyle(.primary)
                        .disabled(!isSelected && selection.count >= maximum)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                        .listRowBackground(Palette.surface)
                    }
                }
            }
            .libraryBackground()
            .searchable(text: $query)
            .navigationTitle("\(selection.count) of \(maximum)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Clear") { selection = [] }
                        .disabled(selection.isEmpty)
                }
            }
            .onAppear {
                language = selection.compactMap { library.knot(id: $0)?.language }.first ?? library.preferences.learningLanguage
            }
            .onChange(of: language) { _, newLanguage in
                // A story is in one language.
                selection.removeAll { library.knot(id: $0)?.language != newLanguage }
            }
        }
    }

    private func toggle(_ knot: Knot) {
        if let index = selection.firstIndex(of: knot.id) {
            selection.remove(at: index)
        } else if selection.count < maximum {
            selection.append(knot.id)
        }
    }
}
