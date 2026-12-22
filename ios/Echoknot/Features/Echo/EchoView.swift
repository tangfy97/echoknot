import SwiftUI

/// Pick a few knots, get a short story that uses them.
struct EchoView: View {
    @Environment(LibraryStore.self) private var library
    @Environment(AIModel.self) private var ai
    @Environment(\.openCapture) private var openCapture
    @Environment(\.requestAIConsent) private var requestAIConsent
    @Environment(AccountModel.self) private var account
    @Environment(\.showPaywall) private var showPaywall

    @State private var chosenIDs: [String] = []
    /// The learner changed the offered words, so new captures leave them alone.
    @State private var isOwnChoice = false
    @State private var showPicker = false
    @State private var isWriting = false
    @State private var errorMessage: String?
    @State private var showLimitAlert = false
    @State private var echoToDelete: Echo?
    @State private var shuffles = 0
    /// The story being read; a new story opens here as soon as it's written.
    @State private var path: [Echo.ID] = []

    private var chosen: [Knot] { chosenIDs.compactMap { library.knot(id: $0) } }

    /// The language of the chosen words, or the learning language when none are chosen.
    private var language: LearningLanguage { chosen.first?.language ?? library.preferences.learningLanguage }

    /// Whether there are words to swap in.
    private var canShuffle: Bool {
        library.knots.lazy.filter { $0.language == language && !$0.needsMeaning }.count > max(chosen.count, StoryWords.offered)
    }

    private var latest: Echo? { library.echoes.first }

    /// A story needs 3 knots with a meaning in one language (the words chosen for it by default);
    /// until some language has that, there's nothing to do here.
    private var hasEnoughWords: Bool {
        StoryWords.language(knots: library.knots, learning: library.preferences.learningLanguage) != nil
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if !hasEnoughWords {
                    ContentUnavailableView {
                        Label { Text("Save a few more words") } icon: { KnotMark(height: 44) }
                    } description: {
                        Text("A story needs at least 3 knots in one language.")
                            .foregroundStyle(Color.muted)
                    } actions: {
                        Button("Capture a word", action: openCapture)
                            .primaryAction()
                            .controlSize(.large)
                    }
                    .emptyStateStyle()
                    .background(Color.paper.ignoresSafeArea())
                } else {
                    list
                }
            }
            // The tab bar names the screen; no title here.
            .toolbar(.hidden, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Echo.ID.self) { id in
                StoryReaderView(echoID: id)
            }
            .onAppear(perform: offerWords)
            // Captures, meanings arriving and deletions all change what can be offered.
            .onChange(of: library.knots.filter { !$0.needsMeaning }.map(\.id)) { offerWords() }
            .onChange(of: library.preferences.learningLanguage) {
                isOwnChoice = false
                offerWords()
            }
            .sheet(isPresented: $showPicker) {
                WordPickerView(selection: Binding(get: { chosenIDs }, set: { choose($0) }), maximum: StoryWords.maximum)
            }
            .alert("No stories left today", isPresented: $showLimitAlert) {
                if !account.hasPremium {
                    Button("See Premium") { showPaywall(.moreStories) }
                }
                Button("OK", role: .cancel) {}
            } message: {
                Text("You can write ^[\(ai.storyLimit) story](inflect: true) a day. More tomorrow.")
            }
            .alert("Couldn't write the story", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("Try again", action: write)
                Button("Cancel", role: .cancel) {}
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
                        WordChip(word: knot.displayWord) {
                            choose(chosenIDs.filter { $0 != knot.id })
                        }
                    }
                    Button {
                        showPicker = true
                    } label: {
                        Text(chosen.isEmpty ? "Choose words" : "Change")
                            .font(.subheadline.weight(.medium))
                            .fixedSize()
                    }
                    .secondaryAction()
                    .buttonBorderShape(.capsule)
                    if canShuffle {
                        Button {
                            choose(StoryWords.shuffle(chosenIDs, knots: library.knots, echoes: library.echoes, in: language))
                            shuffles += 1
                        } label: {
                            Label("Other words", systemImage: "shuffle")
                                .labelStyle(.iconOnly)
                                .font(.subheadline.weight(.medium))
                        }
                        .secondaryAction()
                        .buttonBorderShape(.capsule)
                    }
                }
                .sensoryFeedback(.selection, trigger: shuffles)
                // The other words close the gap a removed one leaves.
                .animation(FlowMotion.change, value: chosenIDs)
                .padding(.vertical, 6)
                .listRowBackground(Color.card)
            } header: {
                GroupTitle("\(chosen.count) of \(StoryWords.maximum) words")
                    .contentTransition(.numericText(value: Double(chosen.count)))
            } footer: {
                if chosen.count < StoryWords.minimum {
                    Text("Choose at least 3.")
                        .foregroundStyle(Color.muted)
                }
            }

            if let latest {
                Section(titled: "Latest story") {
                    NavigationLink(value: latest.id) {
                        EchoRow(echo: latest, isLatest: true)
                    }
                    .id(latest.id)
                    .listRowBackground(Color.card)
                    .swipeActions {
                        Button(role: .destructive) {
                            echoToDelete = latest
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }

            let earlier = library.echoes.dropFirst()
            if !earlier.isEmpty {
                Section(titled: "Earlier stories") {
                    ForEach(Array(earlier)) { echo in
                        NavigationLink(value: echo.id) {
                            EchoRow(echo: echo)
                        }
                        .listRowBackground(Color.card)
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
        .paperBackground()
        .groupedMargins()
        // A new story takes the latest card; the one it replaces moves down into Earlier stories.
        .animation(FlowMotion.change, value: library.echoes.map(\.id))
        .floatingBar {
            VStack(spacing: 0) {
                ActionBar {
                    Button(action: write) {
                        if isWriting {
                            HStack(spacing: 8) {
                                ProgressView().tint(Color.onAccent)
                                Text("Writing…")
                            }
                            .transition(.opacity)
                        } else {
                            Label("Write a story", systemImage: "sparkles")
                                .transition(.opacity)
                        }
                    }
                    .disabled(isWriting || chosen.count < StoryWords.minimum)
                    .animation(FlowMotion.change, value: isWriting)
                }
                if ai.isAllowed, ai.storiesLeft <= 3 {
                    HStack(spacing: 6) {
                        Text("^[\(ai.storiesLeft) story](inflect: true) left today")
                            .foregroundStyle(Color.muted)
                            .contentTransition(.numericText(value: Double(ai.storiesLeft)))
                            .animation(FlowMotion.change, value: ai.storiesLeft)
                        if !account.hasPremium {
                            Button("Get more") { showPaywall(.moreStories) }
                                .fontWeight(.semibold)
                                .buttonStyle(.borderless)
                        }
                    }
                    .font(.footnote)
                    .padding(.bottom, 8)
                }
            }
        }
    }

    /// The learner's own choice of words.
    private func choose(_ ids: [String]) {
        chosenIDs = ids
        isOwnChoice = true
    }

    /// Offers words for the next story, unless the learner chose their own; those only lose words
    /// that were deleted.
    private func offerWords() {
        if isOwnChoice {
            chosenIDs.removeAll { library.knot(id: $0) == nil }
        } else {
            chosenIDs = StoryWords.pick(knots: library.knots, echoes: library.echoes, learning: library.preferences.learningLanguage)
        }
    }

    private func write() {
        guard ai.isAllowed else {
            requestAIConsent(write)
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
                let echo = try await ai.writeStory(from: chosen)
                path = [echo.id]
                // The next story starts from other words.
                isOwnChoice = false
                offerWords()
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
            // A knot's word is set in serif everywhere, as on Today's chips.
            Text(word)
                .font(.system(.callout, design: .serif).weight(.medium))
                .fixedSize()
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .frame(minWidth: 24, minHeight: 24)
                    .tapTarget()
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Remove \(word)")
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .frame(minHeight: 36)
        .background(Color.highlight, in: .capsule)
        .foregroundStyle(Color.highlightInk)
        .transition(.settle.combined(with: .scale(scale: 0.96)))
    }
}

/// Opens recall practice for a story's words. Premium; asks for AI consent first.
struct PracticeRow: View {
    let echo: Echo

    @Environment(AIModel.self) private var ai
    @Environment(AccountModel.self) private var account
    @Environment(\.showPaywall) private var showPaywall
    @Environment(\.requestAIConsent) private var requestAIConsent
    @State private var isPracticing = false

    var body: some View {
        Button(action: open) {
            HStack {
                Label("Practice these words", systemImage: "pencil.and.list.clipboard")
                    .foregroundStyle(Color.ink)
                Spacer(minLength: 8)
                if !account.allows(.practice) {
                    PremiumLockBadge()
                }
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.muted)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contentGroup()
        .accessibilityValue(account.allows(.practice) ? Text(verbatim: "") : Text("Premium"))
        .sheet(isPresented: $isPracticing) {
            PracticeView(echo: echo)
        }
    }

    private func open() {
        guard account.allows(.practice) else {
            showPaywall(.practice)
            return
        }
        guard ai.isAllowed else {
            requestAIConsent { isPracticing = true }
            return
        }
        isPracticing = true
    }
}

/// A story in the list: the latest shows its opening with the words marked, earlier ones a line or two.
private struct EchoRow: View {
    let echo: Echo
    var isLatest = false
    @Environment(LibraryStore.self) private var library

    var body: some View {
        VStack(alignment: .leading, spacing: isLatest ? 10 : 4) {
            Group {
                if isLatest {
                    Highlight.text(echo.story, terms: echo.textForms(in: library))
                        .markedWords()
                        .lineSpacing(5)
                        .lineLimit(6)
                } else {
                    Text(echo.story)
                        .lineLimit(2)
                }
            }
            .font(.story)
            .foregroundStyle(Color.ink)
            HStack(spacing: 6) {
                if echo.isFavorite {
                    Image(systemName: "heart.fill")
                        .foregroundStyle(.tint)
                        .accessibilityLabel("Favorite")
                }
                Text(echo.createdAt.formatted(date: .abbreviated, time: .omitted))
            }
            .font(.caption)
            .foregroundStyle(Color.muted)
        }
        .padding(.vertical, isLatest ? 8 : 2)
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
    /// The words chosen when the picker opened; Cancel puts them back.
    @State private var initialSelection: [String] = []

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
                    .listRowBackground(Color.card)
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
                                    .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.muted))
                            }
                        }
                        .foregroundStyle(Color.ink)
                        .disabled(!isSelected && selection.count >= maximum)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                        .listRowBackground(Color.card)
                    }
                }
            }
            .paperBackground()
            .groupedMargins()
            .searchable(text: $query)
            .overlay {
                if knots.isEmpty {
                    ContentUnavailableView.search(text: query)
                        .emptyStateStyle()
                }
            }
            .navigationTitle("\(selection.count) of \(maximum)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        selection = initialSelection
                        dismiss()
                    }
                }
                ToolbarItem(placement: .bottomBar) {
                    Button("Clear") { selection = [] }
                        .disabled(selection.isEmpty)
                }
            }
            .onAppear {
                initialSelection = selection
                let learning = library.preferences.learningLanguage
                language = selection.compactMap { library.knot(id: $0)?.language }.first
                    ?? (languagesInUse.contains(learning) ? learning : languagesInUse.first ?? learning)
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
