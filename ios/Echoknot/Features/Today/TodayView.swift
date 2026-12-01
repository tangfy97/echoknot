import SwiftUI

/// Home: the day's saying, a field to capture a word, the knot of the day, and recent knots.
struct TodayView: View {
    @Environment(LibraryStore.self) private var library
    @Environment(AIModel.self) private var ai

    private var streak: Int { Streak.days(for: library.knots) }

    /// The same knot all day, a different one tomorrow. Chosen from knots saved before today,
    /// so capturing a word doesn't swap it.
    private var knotOfTheDay: Knot? {
        let startOfToday = Calendar.current.startOfDay(for: .now)
        let ready = library.knots.filter { !$0.needsMeaning }.sorted { $0.createdAt < $1.createdAt }
        let older = ready.filter { $0.createdAt < startOfToday }
        let candidates = older.isEmpty ? Array(ready.prefix(1)) : older
        guard !candidates.isEmpty else { return nil }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: .now) ?? 0
        return candidates[day % candidates.count]
    }

    private var recent: [Knot] {
        Array(library.knots.filter { $0.id != knotOfTheDay?.id }.prefix(5))
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                ScrollView {
                    VStack(spacing: 28) {
                        DailySaying(language: library.preferences.learningLanguage)
                            .padding(.top, 12)
                            .padding(.bottom, 4)
                        QuickCaptureField()
                        if let knot = knotOfTheDay {
                            group("Knot of the day") {
                                NavigationLink(value: knot.id) {
                                    KnotCard(knot: knot)
                                        .padding(Metrics.margin)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .contentShape(.rect)
                                }
                                .buttonStyle(.plain)
                                .contentGroup()
                            }
                        }
                        if !recent.isEmpty {
                            group("Recent") {
                                VStack(spacing: 0) {
                                    ForEach(Array(recent.enumerated()), id: \.element.id) { index, knot in
                                        // New knots slide in at the top.
                                        if index > 0 {
                                            Divider().overlay(Color.hairline).padding(.leading, Metrics.margin)
                                        }
                                        NavigationLink(value: knot.id) {
                                            KnotRow(knot: knot, isFilling: ai.fillingKnotIDs.contains(knot.id), showsChevron: true)
                                                .padding(.horizontal, Metrics.margin)
                                                .padding(.vertical, 12)
                                                .contentShape(.rect)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .contentGroup()
                            }
                        }
                    }
                    .animation(FlowMotion.change, value: library.knots.map(\.id))
                    .padding(.horizontal, Metrics.margin)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                    .frame(maxWidth: Metrics.readableWidth)
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height, alignment: .top)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .background { TodayBackground() }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if streak > 0 {
                    ToolbarItem(placement: .topBarLeading) {
                        Label("\(streak)", systemImage: "flame")
                            .labelStyle(.titleAndIcon)
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Color.clay)
                            // Toolbar items have a fixed height; past this size the number would clip.
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                            .accessibilityLabel(Text("^[\(streak) day](inflect: true) in a row"))
                    }
                }
            }
            .navigationDestination(for: String.self) { id in
                KnotDetailView(knotID: id)
            }
        }
    }

    private func group<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            GroupTitle(title)
                .padding(.leading, Metrics.margin)
            content()
        }
    }
}

/// Paper, warmed at the top like morning light.
private struct TodayBackground: View {
    var body: some View {
        Color.paper
            .overlay(alignment: .top) {
                LinearGradient(colors: [Color.highlight.opacity(0.55), Color.highlight.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 420)
            }
            .ignoresSafeArea()
    }
}

/// Today's date and a saying in the learning language, set like the first page of a book.
struct DailySaying: View {
    let language: LearningLanguage

    var body: some View {
        let saying = Saying.ofTheDay(for: language)
        VStack(alignment: .leading, spacing: 12) {
            Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.footnote.weight(.semibold))
                .textCase(.uppercase)
                .tracking(0.8)
                .foregroundStyle(Color.clay)
            Text(saying.text)
                .font(.system(.title, design: .serif))
                .foregroundStyle(Color.ink)
                .lineSpacing(2)
                .typesettingLanguage(Locale.Language(identifier: language.rawValue))
                .fixedSize(horizontal: false, vertical: true)
            if saying.text != saying.meaning(for: .current) {
                Text(saying.meaning(for: .current))
                    .font(.callout)
                    .foregroundStyle(Color.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Metrics.margin)
        .textSelection(.enabled)
        .accessibilityElement(children: .combine)
    }
}

/// A knot with its example, for the knot of the day.
struct KnotCard: View {
    let knot: Knot

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    word
                    Spacer(minLength: 12)
                    partOfSpeech
                }
                VStack(alignment: .leading, spacing: 4) {
                    word
                    partOfSpeech
                }
            }
            Text(knot.translation)
                .font(.headline)
                .foregroundStyle(Color.muted)
            if let example = knot.example {
                Text(Highlight.attributed(example, terms: [knot.word]))
                    .font(.story)
                    .foregroundStyle(Color.ink)
                    .padding(.top, 4)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var word: some View {
        Text(knot.displayWord)
            .font(.system(.title, design: .serif).weight(.semibold))
            .foregroundStyle(Color.ink)
    }

    @ViewBuilder
    private var partOfSpeech: some View {
        if let partOfSpeech = knot.partOfSpeech {
            PartOfSpeechLabel(partOfSpeech: partOfSpeech)
        }
    }
}

/// Type a word, press Return: it's saved and AI fills the rest. Focus stays for the next word.
struct QuickCaptureField: View {
    @Environment(LibraryStore.self) private var library
    @Environment(AIModel.self) private var ai
    @State private var word = ""
    @State private var language: LearningLanguage?
    @State private var saves = 0
    @FocusState private var focused: Bool
    @Environment(\.dynamicTypeSize) private var textSize

    private var captureLanguage: LearningLanguage { language ?? library.preferences.learningLanguage }
    private var trimmed: String { word.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            field
            if textSize.isAccessibilitySize {
                languageMenu.padding(.leading, Metrics.margin)
            }
        }
        .sensoryFeedback(.success, trigger: saves)
    }

    private var field: some View {
        HStack(spacing: 8) {
            TextField(captureLanguage.sampleWord, text: $word)
                .font(.knotWord)
                .foregroundStyle(Color.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($focused)
                .onSubmit(save)
                .accessibilityLabel(Text("New word in \(captureLanguage.displayName)"))

            if !textSize.isAccessibilitySize {
                languageMenu
            }

            Button(action: save) {
                Image(systemName: "arrow.up")
                    .font(.body.weight(.semibold))
                    .frame(width: 22, height: 22)
            }
            .primaryAction()
            .buttonBorderShape(.circle)
            .disabled(trimmed.isEmpty)
            .accessibilityLabel("Save word")
        }
        .padding(.leading, Metrics.margin)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background(Color.card, in: Capsule())
        .overlay(Capsule().strokeBorder(focused ? Color.clay : Color.fieldBorder, lineWidth: focused ? 1.5 : 1))
        .contentShape(Capsule())
        .onTapGesture { focused = true }
    }

    private var languageMenu: some View {
        Menu {
            Picker("Language", selection: Binding(get: { captureLanguage }, set: { language = $0 })) {
                ForEach(LearningLanguage.allCases) { Text($0.displayName).tag($0) }
            }
        } label: {
            HStack(spacing: 2) {
                Text(captureLanguage.displayName)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .font(.subheadline)
            .foregroundStyle(Color.muted)
            .lineLimit(1)
            .fixedSize()
        }
        .accessibilityLabel(Text("Language, \(captureLanguage.displayName)"))
    }

    private func save() {
        guard !trimmed.isEmpty else { return }
        let knot = library.addKnot(Knot(word: trimmed, language: captureLanguage))
        ai.fillAfterCapture(knotID: knot.id)
        word = ""
        saves += 1
        focused = true
    }
}
