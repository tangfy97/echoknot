import SwiftUI

struct WordbookView: View {
    enum Sort: String, CaseIterable, Identifiable {
        case newest
        case alphabetical

        var id: String { rawValue }

        var label: String {
            switch self {
            case .newest: String(localized: "Newest first")
            case .alphabetical: String(localized: "A to Z")
            }
        }
    }

    @Environment(LibraryStore.self) private var library
    @Environment(AIModel.self) private var ai
    @Environment(\.openCapture) private var openCapture

    @State private var query = ""
    @State private var sort: Sort = .newest
    @State private var language: LearningLanguage?
    @State private var partOfSpeech: WordPartOfSpeech?
    @State private var knotToDelete: Knot?
    @State private var player = WordbookPlayer()
    @Environment(\.scenePhase) private var scenePhase
    /// The day titles read "Today" and "Yesterday", so they turn with the day.
    @Environment(\.today) private var today

    private var languagesInUse: [LearningLanguage] {
        LearningLanguage.allCases.filter { language in library.knots.contains { $0.language == language } }
    }

    private var partsOfSpeechInUse: [WordPartOfSpeech] {
        WordPartOfSpeech.allCases.filter { pos in library.knots.contains { $0.partOfSpeech == pos } }
    }

    private var isFiltered: Bool { language != nil || partOfSpeech != nil }

    private var filtered: [Knot] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return library.knots.filter { knot in
            (language == nil || knot.language == language)
                && (partOfSpeech == nil || knot.partOfSpeech == partOfSpeech)
                && (trimmed.isEmpty
                    || knot.word.localizedStandardContains(trimmed)
                    || knot.translation.localizedStandardContains(trimmed)
                    || (knot.context?.localizedStandardContains(trimmed) ?? false)
                    || knot.tags.contains { $0.localizedStandardContains(trimmed) })
        }
    }

    private struct KnotGroup: Identifiable {
        let title: String
        let knots: [Knot]
        var id: String { title }
    }

    private var groups: [KnotGroup] {
        switch sort {
        case .newest:
            let calendar = Calendar.current
            let byDay = Dictionary(grouping: filtered) { calendar.startOfDay(for: $0.createdAt) }
            return byDay.keys.sorted(by: >).map { day in
                let title: String
                if calendar.isDate(day, inSameDayAs: today) {
                    title = String(localized: "Today")
                } else if calendar.isDateInYesterday(day) {
                    title = String(localized: "Yesterday")
                } else if calendar.isDate(day, equalTo: .now, toGranularity: .year) {
                    title = day.formatted(.dateTime.day().month(.abbreviated))
                } else {
                    title = day.formatted(date: .abbreviated, time: .omitted)
                }
                return KnotGroup(title: title, knots: byDay[day] ?? [])
            }
        case .alphabetical:
            let sorted = filtered.sorted { $0.word.localizedStandardCompare($1.word) == .orderedAscending }
            let byLetter = Dictionary(grouping: sorted) { String($0.word.prefix(1)).uppercased() }
            return byLetter.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }.map {
                KnotGroup(title: $0, knots: byLetter[$0] ?? [])
            }
        }
    }

    var body: some View {
        NavigationStack {
            content
                // The tab bar names the screen; no title here.
                .navigationTitle("")
                .navigationBarTitleDisplayMode(.inline)
                .navigationDestination(for: String.self) { id in
                    KnotDetailView(knotID: id)
                }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { filterMenu }
                    if groups.contains(where: { $0.knots.contains { !$0.needsMeaning } }) {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button {
                                if player.isPlaying { player.stop() } else { player.start(groups.flatMap(\.knots)) }
                            } label: {
                                Label(player.isPlaying ? "Stop" : "Listen", systemImage: player.isPlaying ? "stop.fill" : "play.fill")
                                    .contentTransition(.symbolEffect(.replace))
                            }
                        }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button(action: openCapture) {
                            Label("Capture a word", systemImage: "plus")
                        }
                    }
                }
                // Leaving the list stops the reading.
                .onChange(of: scenePhase) { _, phase in if phase == .background { player.stop() } }
                .onDisappear { player.stop() }
                .confirmationDialog(
                    knotToDelete.map { String(localized: "Delete “\($0.word)”?") } ?? "",
                    isPresented: Binding(get: { knotToDelete != nil }, set: { if !$0 { knotToDelete = nil } }),
                    titleVisibility: .visible,
                    presenting: knotToDelete
                ) { knot in
                    Button("Delete knot", role: .destructive) {
                        library.deleteKnots(ids: [knot.id])
                    }
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        if library.knots.isEmpty {
            ContentUnavailableView {
                Label { Text("No knots yet") } icon: { KnotMark(height: 44) }
            } actions: {
                Button("Capture a word", action: openCapture)
                    .primaryAction()
                    .controlSize(.large)
            }
            .emptyStateStyle()
            .background(Color.paper.ignoresSafeArea())
        } else {
            // A book's index, not a stack of cards: rows sit on paper, divided by hairlines, under
            // sticky day or letter titles.
            ScrollViewReader { proxy in
                List {
                    ForEach(groups) { group in
                        Section {
                            ForEach(group.knots) { knot in
                                NavigationLink(value: knot.id) {
                                    IndexRow(knot: knot, isFilling: ai.fillingKnotIDs.contains(knot.id), isReading: player.currentID == knot.id)
                                }
                                .id(knot.id)
                                .listRowBackground(player.currentID == knot.id ? Color.card : Color.paper)
                                .listRowInsets(EdgeInsets(top: 12, leading: Metrics.margin, bottom: 12, trailing: Metrics.margin))
                                .listRowSeparatorTint(Color.hairline)
                                .swipeActions {
                                    Button(role: .destructive) {
                                        knotToDelete = knot
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                            }
                        } header: {
                            GroupTitle(verbatim: group.title)
                                .padding(.horizontal, Metrics.margin)
                                .padding(.vertical, 6)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.paper)
                                .listRowInsets(EdgeInsets())
                        }
                        .listSectionSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
                .paperBackground()
                // Rows move to their new places when the order or filter changes; typing only fades.
                .animation(FlowMotion.change, value: sort)
                .animation(FlowMotion.change, value: language)
                .animation(FlowMotion.change, value: partOfSpeech)
                .animation(FlowMotion.keystroke, value: query)
                .onChange(of: player.currentID) { _, id in
                    guard let id else { return }
                    withAnimation(FlowMotion.change) { proxy.scrollTo(id, anchor: .center) }
                }
            }
            .searchable(text: $query, prompt: Text("Word, meaning or tag"))
            .overlay {
                if filtered.isEmpty {
                    if query.isEmpty {
                        ContentUnavailableView {
                            Label("No matching knots", systemImage: "line.3.horizontal.decrease.circle")
                        } actions: {
                            Button("Clear filters") {
                                language = nil
                                partOfSpeech = nil
                            }
                        }
                        .emptyStateStyle()
                    } else {
                        ContentUnavailableView.search(text: query)
                            .emptyStateStyle()
                    }
                }
            }
        }
    }

    private var filterMenu: some View {
        Menu {
            Picker("Sort", selection: $sort) {
                ForEach(Sort.allCases) { Text($0.label).tag($0) }
            }
            if languagesInUse.count > 1 {
                Picker("Language", selection: $language) {
                    Text("All languages").tag(LearningLanguage?.none)
                    ForEach(languagesInUse) { Text($0.displayName).tag(Optional($0)) }
                }
            }
            if !partsOfSpeechInUse.isEmpty {
                Picker("Part of speech", selection: $partOfSpeech) {
                    Text("All parts of speech").tag(WordPartOfSpeech?.none)
                    ForEach(partsOfSpeechInUse, id: \.self) { Text($0.label).tag(Optional($0)) }
                }
            }
        } label: {
            Label("Sort and filter", systemImage: isFiltered ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
        }
    }
}

/// One line per word, like a dictionary's index: the word, and its meaning at the end of the
/// line, cut short when it's long (the page has the rest). At accessibility sizes the meaning
/// moves under the word, so every row reads the same way at any one size.
private struct IndexRow: View {
    let knot: Knot
    let isFilling: Bool
    /// Being read aloud, on the way through the list.
    let isReading: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) {
                    word
                    meaning
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    word
                        .layoutPriority(1)
                    Spacer(minLength: 12)
                    meaning
                        .lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .combine)
        // AI's meaning fades in where "Filling in…" was.
        .animation(FlowMotion.change, value: knot.needsMeaning)
        .animation(FlowMotion.change, value: isFilling)
    }

    private var word: some View {
        Text(knot.displayWord)
            .font(.system(.body, design: .serif).weight(.semibold))
            .foregroundStyle(isReading ? Color.clay : Color.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var meaning: some View {
        if knot.needsMeaning {
            HStack(spacing: 6) {
                if isFilling { ProgressView().controlSize(.mini) }
                Text(isFilling ? "Filling in…" : "No meaning yet").italic()
            }
            .font(.subheadline)
            .foregroundStyle(Color.muted)
            .transition(.opacity)
        } else {
            Text(knot.translation)
                .font(.subheadline)
                .foregroundStyle(Color.muted)
                .transition(.opacity)
        }
    }
}
