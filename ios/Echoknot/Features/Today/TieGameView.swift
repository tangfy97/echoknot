import SwiftUI

/// Tie each word to its meaning: draw a thread from one to the other, or tap both. A tied thread
/// stays, passing over the ones before it as the rings of the knot mark do.
struct TieGameView: View {
    @Environment(LibraryStore.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var game: TieGame?
    /// Where each word and meaning sits on the board.
    @State private var frames: [Slot: CGRect] = [:]
    /// Tapped, waiting for its other half.
    @State private var picked: Slot?
    /// The thread being drawn, and where the finger is.
    @State private var drag: (from: Slot, point: CGPoint)?
    /// The last try that didn't fit, shown for a moment.
    @State private var miss: Try?
    /// Tied words, in the order they were tied.
    @State private var threads: [Thread] = []
    @State private var misses = 0

    private enum Slot: Hashable {
        case word(String)
        case meaning(String)

        var id: String {
            switch self {
            case let .word(id), let .meaning(id): id
            }
        }

        var isWord: Bool {
            if case .word = self { true } else { false }
        }
    }

    private struct Try: Equatable {
        let word: String
        let meaning: String
        let token = UUID()
    }

    private struct Thread: Identifiable {
        let id: String
        /// Drawn by hand, so it's already there; a tapped one draws itself.
        let byHand: Bool
    }

    private static let board = "board"

    var body: some View {
        NavigationStack {
            Group {
                if let game {
                    ScrollView {
                        VStack(spacing: 36) {
                            board(game)
                            if game.isFinished {
                                KnotMark(height: 28)
                                    .transition(.settle)
                            }
                        }
                        .padding(.horizontal, Metrics.margin)
                        .padding(.top, 20)
                        .padding(.bottom, 32)
                        .frame(maxWidth: Metrics.readableWidth)
                        .frame(maxWidth: .infinity)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .floatingBar {
                        if game.isFinished {
                            ActionBar {
                                Button("Another round", action: deal)
                            }
                            .transition(.opacity)
                        }
                    }
                } else {
                    ContentUnavailableView("Save a few more words", systemImage: "link")
                        .emptyStateStyle()
                }
            }
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle("Match words")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .onAppear { if game == nil { deal() } }
        .sensoryFeedback(.success, trigger: threads.count) { $1 > $0 }
        .sensoryFeedback(.error, trigger: misses)
        .sensoryFeedback(.selection, trigger: picked) { $1 != nil }
        .task(id: miss) {
            guard miss != nil, (try? await Task.sleep(for: .seconds(0.6))) != nil else { return }
            withAnimation(FlowMotion.change) { miss = nil }
        }
    }

    // MARK: Board

    private func board(_ game: TieGame) -> some View {
        Grid(horizontalSpacing: dynamicTypeSize.isAccessibilitySize ? 28 : 52, verticalSpacing: 18) {
            ForEach(Array(zip(game.pairs, game.meanings)), id: \.0.id) { word, meaning in
                GridRow {
                    card(.word(word.id), text: word.word, in: game)
                    card(.meaning(meaning.id), text: meaning.meaning, in: game)
                }
            }
        }
        .overlay { threadLayer.allowsHitTesting(false).accessibilityHidden(true) }
        .coordinateSpace(.named(Self.board))
        .simultaneousGesture(drawing)
    }

    /// No more lines than words, so a long word shrinks to fit instead of breaking in two.
    /// Chinese and Japanese break anywhere.
    private static func lines(for text: String) -> Int {
        let breaksAnywhere = text.unicodeScalars.contains { (0x3040...0x9FFF).contains($0.value) }
        return breaksAnywhere ? 3 : min(3, max(1, text.split(whereSeparator: \.isWhitespace).count))
    }

    private func card(_ slot: Slot, text: String, in game: TieGame) -> some View {
        let isTied = game.tied.contains(slot.id)
        let isActive = picked == slot || drag?.from == slot || target == slot
        return Button { tap(slot) } label: {
            Text(text)
                .font(slot.isWord ? .system(.body, design: .serif).weight(.semibold) : .subheadline)
                .foregroundStyle(isTied ? Color.highlightInk : Color.ink)
                .lineLimit(Self.lines(for: text))
                .minimumScaleFactor(0.5)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 72, maxHeight: .infinity, alignment: .leading)
                .background(isTied ? Color.highlight : Color.card, in: shape)
                .overlay(shape.strokeBorder(isActive ? Color.clay : .clear, lineWidth: 1.5))
                .overlay(alignment: slot.isWord ? .trailing : .leading) {
                    // Where the thread fastens.
                    Circle()
                        .fill(isTied || isActive ? Color.clay : Color.paper)
                        .overlay(Circle().strokeBorder(isTied || isActive ? Color.clay : Color.fieldBorder, lineWidth: 1.5))
                        .frame(width: Self.pin, height: Self.pin)
                        .offset(x: slot.isWord ? Self.pin / 2 : -Self.pin / 2)
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // Done with, but still to be read: disabled, its text would fade below what reading needs.
        .allowsHitTesting(!isTied)
        .accessibilityAddTraits(picked == slot ? .isSelected : [])
        .accessibilityValue(isTied ? Text("Matched") : Text(verbatim: ""))
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.board)) } action: { frames[slot] = $0 }
        .animation(FlowMotion.keystroke, value: isActive)
        .animation(FlowMotion.change, value: isTied)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 20, style: .continuous) }
    private static let pin: CGFloat = 11

    @ViewBuilder private var threadLayer: some View {
        ZStack {
            ForEach(threads) { thread in
                if let from = anchor(.word(thread.id)), let to = anchor(.meaning(thread.id)) {
                    TiedThread(from: from, to: to, byHand: thread.byHand)
                }
            }
            if let miss, let from = anchor(.word(miss.word)), let to = anchor(.meaning(miss.meaning)) {
                ThreadShape(from: from, to: to)
                    .stroke(Color.muted, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [2, 7]))
                    .transition(.opacity)
            }
            if let drag, let from = anchor(drag.from) {
                ThreadShape(from: from, to: target.flatMap(anchor) ?? drag.point)
                    .stroke(Color.clay, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
        }
    }

    /// The pin on a card's inner edge.
    private func anchor(_ slot: Slot) -> CGPoint? {
        frames[slot].map { CGPoint(x: slot.isWord ? $0.maxX : $0.minX, y: $0.midY) }
    }

    // MARK: Tying

    private var drawing: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .named(Self.board))
            .onChanged { value in
                if drag == nil {
                    guard let from = slot(at: value.startLocation) else { return }
                    picked = nil
                    drag = (from, value.location)
                } else {
                    drag?.point = value.location
                }
            }
            .onEnded { _ in
                if let from = drag?.from, let to = target { attempt(from, to, byHand: true) }
                drag = nil
            }
    }

    /// The card the thread being drawn would tie to.
    private var target: Slot? {
        guard let drag, let slot = slot(at: drag.point), slot.isWord != drag.from.isWord else { return nil }
        return slot
    }

    private func slot(at point: CGPoint) -> Slot? {
        frames.first { slot, frame in
            game?.tied.contains(slot.id) == false && frame.insetBy(dx: -14, dy: -6).contains(point)
        }?.key
    }

    private func tap(_ slot: Slot) {
        guard drag == nil, game?.tied.contains(slot.id) == false else { return }
        if let first = picked, first.isWord != slot.isWord {
            attempt(first, slot, byHand: false)
            picked = nil
        } else {
            picked = picked == slot ? nil : slot
        }
    }

    private func attempt(_ a: Slot, _ b: Slot, byHand: Bool) {
        let word = a.isWord ? a.id : b.id, meaning = a.isWord ? b.id : a.id
        var next = game
        if next?.tie(word: word, meaning: meaning) == true {
            miss = nil
            threads.append(Thread(id: word, byHand: byHand))
            withAnimation(FlowMotion.change) { game = next }
            AccessibilityNotification.Announcement(String(localized: "Matched")).post()
        } else {
            miss = Try(word: word, meaning: meaning)
            misses += 1
            AccessibilityNotification.Announcement(String(localized: "Not a match")).post()
        }
    }

    private func deal() {
        let next = TieGame.round(
            knots: library.knots, learning: library.preferences.learningLanguage,
            count: dynamicTypeSize.isAccessibilitySize ? 3 : 5, last: Set(game?.pairs.map(\.id) ?? [])
        )
        withAnimation(FlowMotion.change) {
            threads = []
            frames = [:]
            picked = nil
            miss = nil
            game = next
        }
    }
}

/// A tied thread, over the ones tied before it with a gap of paper at each crossing.
private struct TiedThread: View {
    let from: CGPoint
    let to: CGPoint
    let byHand: Bool
    @State private var drawn: CGFloat = 0

    var body: some View {
        let end = byHand ? 1 : drawn
        ZStack {
            // Short of both ends, so the gap never covers a pin.
            ThreadShape(from: from, to: to).trim(from: 0.12, to: max(0.12, min(end, 0.88)))
                .stroke(Color.paper, style: StrokeStyle(lineWidth: 7.5, lineCap: .butt))
            ThreadShape(from: from, to: to).trim(from: 0, to: end)
                .stroke(Color.clay, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }
        .onAppear {
            guard !byHand else { return }
            if UIAccessibility.isReduceMotionEnabled { drawn = 1 } else { withAnimation(FlowMotion.travel) { drawn = 1 } }
        }
    }
}

/// A soft S from one pin to the other.
private struct ThreadShape: Shape {
    var from: CGPoint
    var to: CGPoint

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: from)
            let bend = (to.x - from.x) / 2
            path.addCurve(to: to, control1: CGPoint(x: from.x + bend, y: from.y), control2: CGPoint(x: to.x - bend, y: to.y))
        }
    }
}
