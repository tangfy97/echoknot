import SwiftUI
import WidgetKit

@main
struct EchoknotWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        if #available(iOS 18.0, *) {
            CaptureControl()
        }
    }
}

/// Capture a word from the Control Center, the Lock Screen or the Action button.
@available(iOS 18.0, *)
struct CaptureControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "CaptureControl") {
            ControlWidgetButton(action: CaptureIntent()) {
                Label("Capture a word", systemImage: "plus")
            }
        }
        .displayName("Capture a word")
        .description("Opens Echoknot, ready for a word.")
    }
}

/// Today's knot and saying, as on the Today tab. Tapping opens the knot.
struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshot.widgetKind, provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
                .containerBackground(Color.card, for: .widget)
        }
        .configurationDisplayName("Knot of the day")
        .description("Today's word and saying.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}

struct TodayEntry: TimelineEntry {
    let date: Date
    let word: WidgetSnapshot.Word?
    let saying: WidgetSnapshot.Line?

    static var sample: TodayEntry {
        TodayEntry(
            date: .now,
            word: .init(
                id: "", word: "de fiets", meaning: String(localized: "bicycle"), createdAt: .now,
                term: "fiets", example: "Ik ga elke dag met de fiets naar mijn werk.",
                exampleMeaning: String(localized: "I cycle to work every day.")
            ),
            saying: .init(text: "Oefening baart kunst.", meaning: String(localized: "Practice makes perfect."))
        )
    }
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        let snapshot = WidgetSnapshot.load()
        completion(snapshot.flatMap { $0.words.isEmpty ? nil : entry(from: $0, on: .now) } ?? .sample)
    }

    /// One entry for now and one for each of the next three midnights, so the day's word
    /// changes on time even if the app isn't opened.
    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        guard let snapshot = WidgetSnapshot.load() else {
            return completion(Timeline(entries: [TodayEntry(date: .now, word: nil, saying: nil)], policy: .never))
        }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let midnights = (1...3).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let entries = [entry(from: snapshot, on: .now)] + midnights.map { entry(from: snapshot, on: $0) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func entry(from snapshot: WidgetSnapshot, on date: Date) -> TodayEntry {
        TodayEntry(date: date, word: snapshot.word(on: date), saying: snapshot.saying(on: date))
    }
}

struct TodayWidgetView: View {
    let entry: TodayEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        content
            .widgetURL(entry.word.flatMap { URL(string: "echoknot://knot/\($0.id)") })
    }

    /// The word's example when it has one: the sentence the bigger widgets lead with.
    private var example: (text: AttributedString, meaning: String?)? {
        guard let word = entry.word, let example = word.example else { return nil }
        // Widgets don't draw a run's background, so the word is marked in clay and bold instead.
        var text = Highlight.attributed(example, terms: word.forms ?? [word.term ?? word.word])
        for run in text.runs where run.backgroundColor != nil {
            text[run.range].backgroundColor = nil
            text[run.range].foregroundColor = .clay
            text[run.range].inlinePresentationIntent = .stronglyEmphasized
        }
        return (text, word.exampleMeaning)
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryInline:
            if let word = entry.word {
                Text("\(word.word) · \(word.meaning)")
            } else {
                Text(entry.saying?.text ?? "Echoknot")
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 0) {
                if let word = entry.word {
                    Text(word.word)
                        .font(.headline)
                        .widgetAccentable()
                    Text(word.meaning)
                        .foregroundStyle(.secondary)
                } else if let saying = entry.saying {
                    Text(saying.text)
                } else {
                    Text("Echoknot").font(.headline)
                }
            }
            .lineLimit(2)
            .frame(maxWidth: .infinity, alignment: .leading)
        case .systemMedium:
            // One sentence, set large: the word's example, or the day's saying.
            Group {
                if let example {
                    SentenceBlock(text: example.text, meaning: example.meaning)
                } else if let saying = entry.saying {
                    SentenceBlock(text: AttributedString(saying.text), meaning: saying.meaning)
                } else {
                    EmptyMark()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        case .systemLarge:
            VStack(alignment: .leading, spacing: 16) {
                if let example {
                    SentenceBlock(text: example.text, meaning: example.meaning)
                        .frame(maxHeight: .infinity, alignment: .leading)
                    KnotRule(background: .card)
                }
                if let saying = entry.saying {
                    SentenceBlock(text: AttributedString(saying.text), meaning: saying.meaning)
                        .frame(maxHeight: .infinity, alignment: .leading)
                } else if example == nil {
                    EmptyMark()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        default:
            // The day's word alone, as large as it fits.
            VStack(alignment: .leading, spacing: 4) {
                KnotMark(background: .card)
                Spacer(minLength: 8)
                if let word = entry.word {
                    // Largest first; "de fiets" may take a line per word rather than shrink.
                    let parts = word.word.split(separator: " ").map(String.init)
                    ViewThatFits(in: .horizontal) {
                        WordText(word.word, font: .knotTitle)
                        if parts.count == 2 {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(parts, id: \.self) { WordText($0, font: .knotTitle) }
                            }
                        }
                        WordText(word.word, font: .system(.title, design: .serif).weight(.semibold))
                        WordText(word.word, font: .knotWord, lines: 2)
                    }
                    Text(word.meaning)
                        .font(.body)
                        .foregroundStyle(Color.muted)
                        .lineLimit(2)
                } else if let saying = entry.saying {
                    Text(saying.text)
                        .font(.story)
                        .foregroundStyle(Color.ink)
                        .lineLimit(4)
                } else {
                    Text("Echoknot")
                        .font(.knotWord)
                        .foregroundStyle(Color.ink)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}

private struct WordText: View {
    let word: String
    let font: Font
    var lines = 1

    init(_ word: String, font: Font, lines: Int = 1) {
        self.word = word
        self.font = font
        self.lines = lines
    }

    var body: some View {
        Text(word)
            .font(font)
            .foregroundStyle(Color.ink)
            .lineLimit(lines)
            .fixedSize(horizontal: lines == 1, vertical: false)
            .widgetAccentable()
    }
}

/// A sentence in serif with its meaning under it, as large as the space allows.
private struct SentenceBlock: View {
    let text: AttributedString
    let meaning: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .vertical) {
                sentence(.system(.title2, design: .serif), lines: 3)
                sentence(.reading, lines: 3)
                sentence(.story, lines: 4)
                sentence(.callout.leading(.tight), lines: 5)
            }
            if let meaning, !meaning.isEmpty, meaning != String(text.characters) {
                Text(meaning)
                    .font(.subheadline)
                    .foregroundStyle(Color.muted)
                    .lineLimit(2)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func sentence(_ font: Font, lines: Int) -> some View {
        Text(text)
            .font(font)
            .foregroundStyle(Color.ink)
            .lineLimit(lines)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct EmptyMark: View {
    var body: some View {
        KnotMark(background: .card, height: 32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview(as: .systemSmall) {
    TodayWidget()
} timeline: {
    TodayEntry.sample
}

#Preview(as: .systemMedium) {
    TodayWidget()
} timeline: {
    TodayEntry.sample
}

#Preview(as: .systemLarge) {
    TodayWidget()
} timeline: {
    TodayEntry.sample
}
