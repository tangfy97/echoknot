import SwiftUI

/// Home: the day's saying and the streak, one field to look up or add a word, today's new words,
/// then what to learn: the knot of the day and earlier words to recall, meanings hidden until tapped.
struct TodayView: View {
    /// Each change puts the cursor in the field.
    var fieldRequest = 0
    /// Each change opens that knot's page.
    var knotRequest: KnotRequest?

    @State private var path: [String] = []
    /// The chip or card the open knot page zoomed out of, so Back shrinks it into the same place.
    @Namespace private var zoom
    @State private var zoomedID: String?
    /// Owned here so opening a knot can put the keyboard away; it would come back with Today.
    @FocusState private var entryFocused: Bool

    // This body reads no library data. Were it to run again while a page is open, the page
    // zoomed in from Today would be rebuilt, losing its scroll and what was typed on it.
    var body: some View {
        NavigationStack(path: $path) {
            TodayPage(zoom: zoom, entryFocused: $entryFocused, open: open)
                .navigationDestination(for: String.self) { id in
                    KnotDetailView(knotID: id)
                        .zoomTransition(id: id, in: zoom, isEnabled: zoomedID == id)
                }
        }
        .onChange(of: fieldRequest) {
            path = []
            entryFocused = true
        }
        .onChange(of: knotRequest) {
            guard let id = knotRequest?.id else { return }
            zoomedID = nil
            entryFocused = false
            path = [id]
        }
    }

    /// Opens a knot's page: zoomed out of its chip or card when one was tapped, pushed otherwise.
    private func open(_ id: String, zoom: Bool) {
        zoomedID = zoom ? id : nil
        entryFocused = false
        path.append(id)
    }
}

private struct TodayPage: View {
    let zoom: Namespace.ID
    var entryFocused: FocusState<Bool>.Binding
    let open: (_ id: String, _ zoom: Bool) -> Void

    @Environment(LibraryStore.self) private var library
    @Environment(AIModel.self) private var ai
    @State private var query = ""
    /// Carries a saved word from the field to its chip.
    @Namespace private var capture
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.today) private var today
    /// Knots whose meaning the learner has shown today.
    @State private var revealed: Set<String> = []
    @State private var isMatching = false

    /// Enough words in one language to tie to their meanings.
    private var canMatch: Bool {
        StoryWords.language(knots: library.knots, learning: library.preferences.learningLanguage) != nil
    }

    /// What the day's picks are made with: now, or the day the app says it is once that has moved on.
    private var now: Date { max(today, .now) }
    private var streak: Int { Streak.days(for: library.knots, now: now) }

    /// The same knot all day, a different one tomorrow. Chosen from knots saved before today,
    /// so capturing a word doesn't swap it.
    private var knotOfTheDay: Knot? {
        let ready = library.knots.filter { !$0.needsMeaning }.sorted { $0.createdAt < $1.createdAt }
        return DailyPick.ofTheDay(ready, createdAt: \.createdAt, on: now)
    }

    /// Words saved today, newest first: the capture's confirmation. Wordbook keeps the rest.
    private var savedToday: [Knot] {
        let picked = knotOfTheDay?.id
        return library.knots.filter { Calendar.current.isDate($0.createdAt, inSameDayAs: now) && $0.id != picked }
    }

    /// Up to three earlier words to recall: those saved 1, 3, 7, 14, 30… days ago come first, as
    /// spaced practice would bring them back; the day's own pick of the rest fills the gaps. Fixed
    /// for the day, worked out from save dates alone.
    private var recall: [Knot] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let day = DailyPick.day(now, calendar: calendar)
        let picked = knotOfTheDay?.id
        let older = library.knots.filter { !$0.needsMeaning && $0.id != picked && $0.createdAt < today }
        func age(_ knot: Knot) -> Int {
            calendar.dateComponents([.day], from: calendar.startOfDay(for: knot.createdAt), to: today).day ?? 0
        }
        let due = older.filter { Self.recallDays.contains(age($0)) }.sorted { age($0) < age($1) }
        let rest = older.filter { !Self.recallDays.contains(age($0)) }.sorted { $0.dailyOrder(day) < $1.dailyOrder(day) }
        return Array((due + rest).prefix(3))
    }

    private static let recallDays: Set<Int> = [1, 3, 7, 14, 30, 60, 120, 240, 365]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                // At accessibility sizes the saying fills the first screen, so it ends the page instead.
                if dynamicTypeSize.isAccessibilitySize {
                    WordEntryField(word: $query, focused: entryFocused, open: { open($0, false) }, capture: reduceMotion ? nil : capture)
                } else {
                    TodayHeader(language: library.preferences.learningLanguage, streak: streak)
                    WordEntryField(word: $query, focused: entryFocused, open: { open($0, false) }, capture: reduceMotion ? nil : capture)
                }
                // While a word is being typed, its matches are the whole page.
                if query.isEmpty {
                    if !savedToday.isEmpty {
                        FlowLayout(spacing: 8) {
                            ForEach(savedToday) { knot in
                                Button { open(knot.id, true) } label: {
                                    TodayWordChip(knot: knot, isFilling: ai.fillingKnotIDs.contains(knot.id))
                                        .zoomSource(id: knot.id, in: zoom)
                                }
                                .modifier(CaptureLanding(id: knot.id, namespace: reduceMotion ? nil : capture))
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    if knotOfTheDay != nil || !recall.isEmpty {
                        // A section break, as in a book: what was captured above, what to learn below.
                        KnotRule()
                            .padding(.horizontal, Metrics.margin)
                    }
                    if let knot = knotOfTheDay {
                        VStack(alignment: .leading, spacing: 8) {
                            GroupTitle("Knot of the day")
                                .padding(.leading, Metrics.margin)
                            DayKnotCard(knot: knot, isRevealed: revealed.contains(knot.id)) {
                                tap(knot, zoom: true)
                            }
                            .zoomSource(id: knot.id, in: zoom, cornerRadius: Metrics.groupRadius)
                        }
                    }
                    if !recall.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                GroupTitle("Recall")
                                if canMatch {
                                    Spacer(minLength: 12)
                                    // The same words another way, so it sits with their title.
                                    matchButton
                                }
                            }
                            .padding(.horizontal, Metrics.margin)
                            VStack(spacing: 0) {
                                ForEach(Array(recall.enumerated()), id: \.element.id) { index, knot in
                                    if index > 0 {
                                        Divider().overlay(Color.hairline).padding(.leading, Metrics.margin)
                                    }
                                    RecallRow(knot: knot, isRevealed: revealed.contains(knot.id)) {
                                        tap(knot, zoom: false)
                                    }
                                }
                            }
                            .contentGroup()
                        }
                    } else if canMatch {
                        // Everything was saved today: nothing to recall yet, but enough to match.
                        matchButton
                            .padding(.horizontal, Metrics.margin)
                    }
                    if dynamicTypeSize.isAccessibilitySize {
                        TodayHeader(language: library.preferences.learningLanguage, streak: streak)
                    }
                }
            }
            .animation(FlowMotion.travel, value: library.knots.map(\.id))
            .animation(FlowMotion.change, value: query.isEmpty)
            .animation(FlowMotion.change, value: revealed)
            // A chip narrows as its spinner leaves; the chips after it close up with it.
            .animation(FlowMotion.change, value: ai.fillingKnotIDs)
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 8)
            .padding(.bottom, 32)
            .frame(maxWidth: Metrics.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.immediately)
        .background { TodayBackground() }
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.selection, trigger: revealed) { old, new in new.count > old.count }
        .fullScreenCover(isPresented: $isMatching) { TieGameView() }
        // A new day hides the meanings again.
        .onChange(of: today) { revealed = [] }
    }

    private var matchButton: some View {
        Button { isMatching = true } label: {
            Label("Match words", systemImage: "link")
                .font(.subheadline.weight(.semibold))
                .tapTarget()
        }
        .buttonStyle(.borderless)
    }

    /// The first tap shows a hidden meaning, once the learner has tried to recall it; the next
    /// opens the knot.
    private func tap(_ knot: Knot, zoom: Bool) {
        if revealed.contains(knot.id) {
            open(knot.id, zoom)
        } else {
            revealed.insert(knot.id)
        }
    }
}

private extension Knot {
    /// A stable place for this knot in the day's order: the same all day, shuffled tomorrow.
    func dailyOrder(_ day: Int) -> UInt64 {
        var hash: UInt64 = 5381 &+ UInt64(truncatingIfNeeded: day)
        for byte in id.utf8 { hash = (hash << 5) &+ hash &+ UInt64(byte) }
        return hash
    }
}

private extension View {
    /// Marks the view a knot page zooms out of (iOS 18 and later).
    @ViewBuilder
    func zoomSource(id: String, in namespace: Namespace.ID, cornerRadius: CGFloat? = nil) -> some View {
        if #available(iOS 18.0, *), let cornerRadius {
            matchedTransitionSource(id: id, in: namespace) {
                $0.clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)).background(Color.card)
            }
        } else if #available(iOS 18.0, *) {
            matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
    }

    /// Zooms the page out of its source instead of pushing it (iOS 18 and later).
    @ViewBuilder
    func zoomTransition(id: String, in namespace: Namespace.ID, isEnabled: Bool) -> some View {
        if #available(iOS 18.0, *), isEnabled {
            navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            self
        }
    }
}

/// Where a saved word lands: its chip starts at the word in the field and moves down into place.
private struct CaptureLanding: ViewModifier {
    let id: String
    let namespace: Namespace.ID?

    func body(content: Content) -> some View {
        if let namespace {
            content.matchedGeometryEffect(id: id, in: namespace, properties: .position)
        } else {
            content
        }
    }
}

/// Paper, warmed at the top like morning light.
private struct TodayBackground: View {
    var body: some View {
        Color.paper
            .overlay(alignment: .top) {
                LinearGradient(colors: [Color.highlight.opacity(0.55), Color.highlight.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 360)
            }
            .ignoresSafeArea()
    }
}

/// The page's head: a saying in the learning language, set in serif with its opening quote hung in
/// the margin, its meaning under it, and the streak at the top right.
private struct TodayHeader: View {
    let language: LearningLanguage
    let streak: Int

    var body: some View {
        let saying = Saying.ofTheDay(for: language)
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(saying.text)
                    .font(.system(.title2, design: .serif).italic())
                    .foregroundStyle(Color.ink)
                    .typesettingLanguage(Locale.Language(identifier: language.rawValue))
                    .fixedSize(horizontal: false, vertical: true)
                    // Hanging punctuation: the quote sits outside the text's edge.
                    .overlay(alignment: .topLeading) {
                        Text(verbatim: "“")
                            .font(.system(.title2, design: .serif).italic())
                            .foregroundStyle(Color.clay)
                            .alignmentGuide(.leading) { $0[.trailing] + 2 }
                            .accessibilityHidden(true)
                    }
                if saying.text != saying.meaning(for: .current) {
                    Text(saying.meaning(for: .current))
                        .font(.subheadline)
                        .foregroundStyle(Color.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .textSelection(.enabled)
            .accessibilityElement(children: .combine)

            Spacer(minLength: 0)

            // Always laid out, so the saying keeps its lines when the first streak day appears.
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Image(systemName: "flame.fill")
                Text(max(streak, 1), format: .number)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(streak)))
            }
            .font(.headline)
            .foregroundStyle(Color.clay)
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .opacity(streak > 0 ? 1 : 0)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("^[\(streak) day](inflect: true) in a row"))
            .accessibilityHidden(streak == 0)
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 16)
        .padding(.bottom, 4)
    }
}

/// A word saved today, as a small capsule. Spins while AI fills it.
private struct TodayWordChip: View {
    let knot: Knot
    let isFilling: Bool

    var body: some View {
        HStack(spacing: 6) {
            Text(knot.displayWord)
                .font(.system(.subheadline, design: .serif).weight(.semibold))
                .foregroundStyle(Color.ink)
            if isFilling {
                ProgressView()
                    .controlSize(.mini)
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.card, in: Capsule())
        .fixedSize()
    }
}

/// The knot of the day, to learn by recalling: the word, its sound and its example in the open,
/// its meaning and the example's translation softly hidden until the learner taps.
private struct DayKnotCard: View {
    let knot: Knot
    let isRevealed: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(knot.displayWord)
                        .font(.knotTitle)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        // Room for the listen button that sits over the corner.
                        .padding(.trailing, 44)
                    if let partOfSpeech = knot.partOfSpeech {
                        PartOfSpeechLabel(partOfSpeech: partOfSpeech)
                    }
                }
                HiddenText(knot.translation, isRevealed: isRevealed)
                    .font(.title3)
                    .foregroundStyle(Color.ink)
                if let example = knot.example?.nilIfEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Highlight.text(example, terms: knot.textForms)
                            .markedWords()
                            .font(.story)
                            .foregroundStyle(Color.ink)
                            .lineSpacing(4)
                        if let translation = knot.exampleTranslation?.nilIfEmpty {
                            HiddenText(translation, isRevealed: isRevealed)
                                .font(.subheadline)
                                .foregroundStyle(Color.muted)
                        }
                    }
                    .padding(.top, 8)
                }
            }
            .padding(Metrics.margin)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // The card reads as one element; Listen stays its own, so VoiceOver can reach it.
        .accessibilityElement(children: .combine)
        .accessibilityHint(isRevealed ? Text(verbatim: "") : Text("Show meaning"))
        .contentGroup()
        .overlay(alignment: .topTrailing) {
            SpeakButton(text: knot.displayWord, language: knot.language, id: "today:\(knot.id)")
                .padding(.top, 12)
                .padding(.trailing, 8)
        }
    }
}

/// An earlier word to recall: the word and when it was saved; its meaning hidden until tapped.
private struct RecallRow: View {
    let knot: Knot
    let isRevealed: Bool
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
            layout {
                VStack(alignment: .leading, spacing: 2) {
                    Text(knot.displayWord)
                        .font(.knotWord)
                        .foregroundStyle(Color.ink)
                    Text(knot.createdAt, format: .relative(presentation: .named))
                        .font(.footnote)
                        .foregroundStyle(Color.muted)
                }
                .layoutPriority(1)
                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer(minLength: 12)
                }
                HiddenText(knot.translation, isRevealed: isRevealed)
                    .font(.body)
                    .foregroundStyle(Color.muted)
                    .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
                    .lineLimit(isRevealed ? 3 : 1)
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(isRevealed ? Text(verbatim: "") : Text("Show meaning"))
    }
}

/// Text the learner tries to recall first: blurred and silent to VoiceOver until revealed.
private struct HiddenText: View {
    let text: String
    let isRevealed: Bool

    init(_ text: String, isRevealed: Bool) {
        self.text = text
        self.isRevealed = isRevealed
    }

    var body: some View {
        Text(text)
            .fixedSize(horizontal: false, vertical: true)
            .blur(radius: isRevealed ? 0 : 7, opaque: false)
            .opacity(isRevealed ? 1 : 0.7)
            .accessibilityHidden(!isRevealed)
    }
}

/// The one way in: type a word to find it in the wordbook, or press Return to add it.
/// AI fills a new word's meaning a moment later. Focus stays for the next word.
struct WordEntryField: View {
    @Binding var word: String
    var focused: FocusState<Bool>.Binding
    let open: (String) -> Void
    /// Where the saved word's chip lands; nil skips the move.
    var capture: Namespace.ID? = nil

    @Environment(LibraryStore.self) private var library
    @Environment(AIModel.self) private var ai
    @State private var language: LearningLanguage?
    @State private var saves = 0
    /// The id the word being typed will have once saved, so its chip can start where the word is.
    @State private var draftID = UUID().uuidString
    @Environment(\.dynamicTypeSize) private var textSize

    private var captureLanguage: LearningLanguage { language ?? library.preferences.learningLanguage }
    /// The word as typed, with stray spaces removed. AI fixes casing and typos when it fills.
    private var trimmed: String { word.split(whereSeparator: \.isWhitespace).joined(separator: " ") }

    /// Knots in this language that match what's typed, closest first.
    private var matches: [Knot] {
        guard !trimmed.isEmpty else { return [] }
        let found = library.knots.filter {
            $0.language == captureLanguage
                && ($0.displayWord.localizedStandardContains(trimmed) || $0.translation.localizedStandardContains(trimmed))
        }
        return Array(found.sorted { lhs, rhs in
            let l = lhs.word.lowercased().hasPrefix(trimmed.lowercased())
            let r = rhs.word.lowercased().hasPrefix(trimmed.lowercased())
            return l != r ? l : lhs.word.count < rhs.word.count
        }.prefix(4))
    }

    /// A knot that already is this word, so Return opens it instead of adding a twin.
    private var existing: Knot? {
        library.knot(matching: trimmed, language: captureLanguage)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            field
            if textSize.isAccessibilitySize {
                languageMenu.padding(.leading, Metrics.margin)
            }
            if !matches.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(matches.enumerated()), id: \.element.id) { index, knot in
                        if index > 0 {
                            Divider().overlay(Color.hairline).padding(.leading, Metrics.margin)
                        }
                        Button { open(knot.id) } label: {
                            KnotRow(knot: knot, isFilling: ai.fillingKnotIDs.contains(knot.id), showsChevron: true)
                                .padding(.horizontal, Metrics.margin)
                                .padding(.vertical, 10)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .contentGroup()
                .transition(.opacity)
            }
        }
        .animation(FlowMotion.keystroke, value: matches.map(\.id))
        .sensoryFeedback(.success, trigger: saves)
        // A language picked here lasts until the learner changes what they're learning.
        .onChange(of: library.preferences.learningLanguage) { language = nil }
    }

    private var field: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.muted)
                .accessibilityHidden(true)
            TextField(captureLanguage.sampleWord, text: $word)
                .font(.system(.title3, design: .serif).weight(.semibold))
                .foregroundStyle(Color.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(existing == nil ? .done : .go)
                .focused(focused)
                .onSubmit(submit)
                .accessibilityLabel(Text("Look up or add a word in \(captureLanguage.displayName)"))
                .overlay(alignment: .leading) {
                    // An invisible copy of the typed word marks where its chip sets off from.
                    if let capture, !trimmed.isEmpty {
                        Text(verbatim: trimmed)
                            .font(.system(.title3, design: .serif).weight(.semibold))
                            .fixedSize()
                            .hidden()
                            .matchedGeometryEffect(id: draftID, in: capture, properties: .position)
                            .accessibilityHidden(true)
                    }
                }

            if !textSize.isAccessibilitySize {
                languageMenu
            }

            // With nothing typed there is nothing to send, so the same place takes a photo.
            if word.isEmpty {
                PhotoWordsButton(language: captureLanguage)
            } else {
                Button(action: submit) {
                    Image(systemName: existing == nil ? "arrow.up" : "arrow.forward")
                        .font(.body.weight(.bold))
                        // The circle keeps its size, so the arrow stops growing before it fills it.
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        // With the button's own inset, a 44-point circle.
                        .frame(width: 30, height: 30)
                        .contentTransition(.symbolEffect(.replace))
                }
                .primaryAction()
                .buttonBorderShape(.circle)
                .disabled(trimmed.isEmpty)
                .accessibilityLabel(existing == nil ? Text("Add word") : Text("Open word"))
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, 7)
        .padding(.vertical, 7)
        .background(Color.card, in: Capsule())
        .overlay(Capsule().strokeBorder(focused.wrappedValue ? Color.clay : Color.fieldBorder, lineWidth: focused.wrappedValue ? 1.5 : 1))
        .shadow(color: Color.ink.opacity(0.08), radius: 16, y: 6)
        .contentShape(Capsule())
        .onTapGesture { focused.wrappedValue = true }
    }

    private var languageMenu: some View {
        Menu {
            Picker("Language", selection: Binding(get: { captureLanguage }, set: { language = $0 })) {
                ForEach(LearningLanguage.choices(including: captureLanguage)) { Text($0.displayName).tag($0) }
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

    private func submit() {
        guard !trimmed.isEmpty else { return }
        if let existing {
            word = ""
            open(existing.id)
            return
        }
        let knot = library.addKnot(Knot(id: draftID, word: trimmed, language: captureLanguage))
        ai.fillAfterCapture(knotID: knot.id)
        word = ""
        draftID = UUID().uuidString
        saves += 1
        focused.wrappedValue = true
    }
}
