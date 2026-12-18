import Foundation
import NaturalLanguage

/// A word saved from another app through the share sheet, waiting for the app to add it.
struct SharedCapture: Codable, Equatable, Identifiable, Sendable {
    var id = UUID().uuidString
    var word: String
    /// The sentence it came in, when more than the word was shared.
    var context: String?
    var createdAt = Date()
}

/// Words the share extension saved, in the App Group until the app takes them. The extension
/// can't open the library, so it leaves them here.
enum ShareInbox {
    static var fileURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: WidgetSnapshot.appGroup)?
            .appendingPathComponent("share-inbox.json")
    }

    static func append(_ capture: SharedCapture, at url: URL? = fileURL) throws {
        guard let url else { return }
        try write(read(url) + [capture], to: url)
    }

    /// Everything waiting, oldest first, and an empty inbox after.
    static func take(at url: URL? = fileURL) -> [SharedCapture] {
        guard let url else { return [] }
        let captures = read(url)
        if !captures.isEmpty { try? FileManager.default.removeItem(at: url) }
        return captures
    }

    private static func read(_ url: URL) -> [SharedCapture] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([SharedCapture].self, from: data)) ?? []
    }

    private static func write(_ captures: [SharedCapture], to url: URL) throws {
        try JSONEncoder().encode(captures).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

/// Shared text, cut into what the share sheet offers: its words, and the sentence each is in.
struct SharedText: Equatable {
    struct Token: Equatable, Identifiable {
        var id: Int
        var word: String
        var sentence: String
    }

    let tokens: [Token]

    init(_ text: String, limit: Int = 80) {
        let text = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1000))
        var tokens: [Token] = []
        let sentences = NLTokenizer(unit: .sentence)
        sentences.string = text
        let words = NLTokenizer(unit: .word)
        sentences.enumerateTokens(in: text.startIndex..<text.endIndex) { sentenceRange, _ in
            let part = String(text[sentenceRange])
            let sentence = part.trimmingCharacters(in: .whitespacesAndNewlines)
            words.string = part
            words.enumerateTokens(in: part.startIndex..<part.endIndex) { range, _ in
                tokens.append(Token(id: tokens.count, word: String(part[range]), sentence: sentence))
                return tokens.count < limit
            }
            return tokens.count < limit
        }
        self.tokens = tokens
    }

    /// One word shared on its own goes straight into the field.
    var singleWord: String? { tokens.count == 1 ? tokens[0].word : nil }
}
