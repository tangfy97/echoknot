import SwiftUI
import WidgetKit

@main
struct EchoknotWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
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
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct TodayEntry: TimelineEntry {
    let date: Date
    let word: WidgetSnapshot.Word?
    let saying: WidgetSnapshot.Line?

    static var sample: TodayEntry {
        TodayEntry(
            date: .now,
            word: .init(id: "", word: "de fiets", meaning: String(localized: "bicycle"), createdAt: .now),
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
            VStack(alignment: .leading, spacing: 12) {
                if let word = entry.word {
                    WordBlock(word: word)
                    KnotRule(background: .card)
                } else {
                    KnotMark(background: .card)
                    Spacer(minLength: 0)
                }
                if let saying = entry.saying {
                    SayingBlock(saying: saying, lines: entry.word == nil ? 3 : 1)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        default:
            VStack(alignment: .leading, spacing: 0) {
                KnotMark(background: .card)
                Spacer(minLength: 8)
                if let word = entry.word {
                    WordBlock(word: word)
                } else if let saying = entry.saying {
                    SayingBlock(saying: saying, lines: 3)
                } else {
                    Text("Echoknot")
                        .font(.knotWord)
                        .foregroundStyle(Color.ink)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}

private struct WordBlock: View {
    let word: WidgetSnapshot.Word

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(word.word)
                .font(.knotWord)
                .foregroundStyle(Color.ink)
                .lineLimit(2)
                .widgetAccentable()
            Text(word.meaning)
                .font(.subheadline)
                .foregroundStyle(Color.muted)
                .lineLimit(2)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct SayingBlock: View {
    let saying: WidgetSnapshot.Line
    let lines: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(saying.text)
                .font(.story)
                .foregroundStyle(Color.ink)
                .lineLimit(lines)
            if saying.text != saying.meaning {
                Text(saying.meaning)
                    .font(.footnote)
                    .foregroundStyle(Color.muted)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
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
