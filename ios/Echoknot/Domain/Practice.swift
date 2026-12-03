import Foundation

/// One recall exercise: a new sentence with one of the learner's words blanked out.
struct PracticeItem: Codable, Equatable, Hashable, Sendable {
    static let blank = "___"

    /// The knot's word, as the app sent it.
    let word: String
    /// The sentence with `blank` where the word goes.
    let sentence: String
    /// What fills the blank, in the form the sentence needs.
    let answer: String
    /// The whole sentence in the learner's language.
    let hint: String

    /// The sentence before and after the blank.
    var parts: (before: String, after: String) {
        let pieces = sentence.components(separatedBy: Self.blank)
        return (pieces.first ?? sentence, pieces.dropFirst().joined(separator: Self.blank))
    }

    /// The sentence with the answer in place, for listening and VoiceOver.
    var completed: String { sentence.replacingOccurrences(of: Self.blank, with: answer) }
}

struct PracticeResult: Codable, Equatable, Sendable {
    let items: [PracticeItem]
}

/// The learner's own sentence, checked: what changed and why.
struct SentenceCheck: Codable, Equatable, Sendable {
    enum Verdict: String, Codable, Sendable {
        /// A native speaker would say it as written.
        case correct
        /// Mistakes fixed in `corrected`.
        case fixed
        /// Not a sentence in the language, or the word isn't in it.
        case unclear
    }

    struct Change: Codable, Equatable, Hashable, Sendable {
        let from: String
        let to: String
        let why: String
    }

    let verdict: Verdict
    let corrected: String
    let changes: [Change]
    /// "good", or "off" when the word means something else here or natives wouldn't use it so.
    let wordUse: String
    let wordNote: String
    /// `corrected` in the learner's language.
    let translation: String

    var usesWordWell: Bool { wordUse != "off" }
}

/// How close a typed answer is to a recall exercise's answer.
enum PracticeGrade: Equatable, Sendable {
    case right
    /// Only accents, capitals, an article or one letter differ.
    case close
    case wrong

    private static let articles: Set<String> = [
        "de", "het", "een", "der", "die", "das", "den", "dem", "ein", "eine", "einen",
        "the", "a", "an", "le", "la", "les", "l'", "un", "une", "el", "los", "las", "una",
        "il", "lo", "gli", "o", "os", "as", "um", "uma", "en", "ett", "et", "ei",
    ]

    static func grade(_ typed: String, answer: String, locale: Locale = .current) -> PracticeGrade {
        let given = normalized(typed, locale: locale)
        let expected = normalized(answer, locale: locale)
        guard !given.isEmpty else { return .wrong }
        if given == expected { return .right }

        let bareGiven = withoutArticle(given)
        let bareExpected = withoutArticle(expected)
        let folded = { (value: String) in value.folding(options: [.diacriticInsensitive, .widthInsensitive], locale: locale) }
        if bareGiven == bareExpected || folded(bareGiven) == folded(bareExpected) { return .close }
        let allowed = bareExpected.count >= 9 ? 2 : bareExpected.count >= 4 ? 1 : 0
        return distance(folded(bareGiven), folded(bareExpected)) <= allowed ? .close : .wrong
    }

    private static func normalized(_ value: String, locale: Locale) -> String {
        value.lowercased(with: locale)
            .replacingOccurrences(of: "’", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters).subtracting(CharacterSet(charactersIn: "'")))
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    private static func withoutArticle(_ value: String) -> String {
        if value.hasPrefix("l'") { return String(value.dropFirst(2)) }
        let words = value.split(separator: " ", maxSplits: 1).map(String.init)
        guard words.count == 2, articles.contains(words[0]) else { return value }
        return words[1]
    }

    /// Edit distance between two short strings.
    private static func distance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        guard !a.isEmpty else { return b.count }
        guard !b.isEmpty else { return a.count }
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            previous = current
        }
        return previous[b.count]
    }
}
