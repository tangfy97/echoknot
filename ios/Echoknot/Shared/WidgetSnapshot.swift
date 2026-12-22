import Foundation

/// The day's picks, worked out the same way in the app and its widgets: the same all day, a
/// different one tomorrow.
enum DailyPick {
    static func day(_ date: Date, calendar: Calendar = .current) -> Int {
        calendar.ordinality(of: .day, in: .era, for: date) ?? 0
    }

    /// The knot of the day, from items oldest first. Chosen from those saved before the day, so
    /// capturing a word doesn't swap it; on the first day, the first word.
    static func ofTheDay<Item>(_ items: [Item], createdAt: (Item) -> Date, on date: Date = .now, calendar: Calendar = .current) -> Item? {
        let startOfDay = calendar.startOfDay(for: date)
        let older = items.filter { createdAt($0) < startOfDay }
        let candidates = older.isEmpty ? Array(items.prefix(1)) : older
        guard !candidates.isEmpty else { return nil }
        return candidates[day(date, calendar: calendar) % candidates.count]
    }
}

/// What the widgets show, written by the app into the shared App Group container. It holds every
/// word with a meaning and the learning language's sayings, so a widget can pick tomorrow's
/// without the app running.
struct WidgetSnapshot: Codable, Equatable, Sendable {
    struct Word: Codable, Equatable, Sendable {
        var id: String
        /// As shown, with its article: "de fiets".
        var word: String
        var meaning: String
        var createdAt: Date
        /// The bare word, to mark in the example.
        var term: String?
        var example: String?
        var exampleMeaning: String?
        /// The word and its other forms, when it has any, to mark in the example.
        var forms: [String]?
    }

    struct Line: Codable, Equatable, Sendable {
        var text: String
        var meaning: String
    }

    /// Oldest first.
    var words: [Word]
    var sayings: [Line]

    static let appGroup = "group.com.tangspark.echoknot"
    static let widgetKind = "TodayWidget"

    func word(on date: Date, calendar: Calendar = .current) -> Word? {
        DailyPick.ofTheDay(words, createdAt: \.createdAt, on: date, calendar: calendar)
    }

    func saying(on date: Date, calendar: Calendar = .current) -> Line? {
        guard !sayings.isEmpty else { return nil }
        return sayings[DailyPick.day(date, calendar: calendar) % sayings.count]
    }

    static var fileURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appendingPathComponent("widget-snapshot.json")
    }

    static func load(from url: URL? = fileURL) -> WidgetSnapshot? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    /// Writes the snapshot if it differs from the one there. Returns whether it wrote.
    @discardableResult
    func save(to url: URL? = fileURL) throws -> Bool {
        guard let url, Self.load(from: url) != self else { return false }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        try encoder.encode(self).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        return true
    }
}
