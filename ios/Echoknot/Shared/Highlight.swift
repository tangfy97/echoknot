import SwiftUI

enum Highlight {
    /// Where each term (and its short inflections) appears in `text`, longest terms first, never
    /// overlapping: fiets → fietsen, fietsje, but not longer words built on it (regen →
    /// regenachtige). Chinese and Japanese are written without spaces, so there a term is found
    /// anywhere, exactly as written.
    static func ranges(in text: String, terms: [String]) -> [(range: Range<String.Index>, term: String)] {
        let sortedTerms = Set(terms.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) })
            .filter { !$0.isEmpty }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0 < $1 }
        var found: [(range: Range<String.Index>, term: String)] = []
        for term in sortedTerms {
            guard let regex = regex(for: term) else { continue }
            for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                guard let range = Range(match.range, in: text), !found.contains(where: { $0.range.overlaps(range) }) else { continue }
                found.append((range, term))
            }
        }
        return found
    }

    /// `text` with each word in `terms` marked, and the word being read aloud on top of them.
    static func attributed(_ text: String, terms: [String], spoken: NSRange? = nil) -> AttributedString {
        var result = AttributedString(text)
        for (range, _) in ranges(in: text, terms: terms) {
            guard let lower = AttributedString.Index(range.lowerBound, within: result),
                  let upper = AttributedString.Index(range.upperBound, within: result) else { continue }
            result[lower..<upper].backgroundColor = Color.highlight
            result[lower..<upper].foregroundColor = Color.highlightInk
        }
        if let spoken, let range = Range(spoken, in: text),
           let lower = AttributedString.Index(range.lowerBound, within: result),
           let upper = AttributedString.Index(range.upperBound, within: result) {
            result[lower..<upper].backgroundColor = Color.clay
            result[lower..<upper].foregroundColor = Color.onAccent
        }
        return result
    }

    /// A story is marked again at every word read aloud, so each term's pattern is kept.
    private static let cache = NSCache<NSString, NSRegularExpression>()

    private static func regex(for term: String) -> NSRegularExpression? {
        if let cached = cache.object(forKey: term as NSString) { return cached }
        let escaped = NSRegularExpression.escapedPattern(for: term)
        let pattern: String
        if term.unicodeScalars.contains(where: isWrittenWithoutSpaces) {
            pattern = escaped
        } else {
            // A one- or two-letter word takes no ending: "op" is not in "open". Hangul packs a word
            // into two syllables, so it does: 창문 → 창문을.
            let takesEnding = term.count > 2 || term.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) }
            let ending = takesEnding ? "[\\p{L}\\p{M}'’-]{0,4}" : ""
            pattern = "(?<![\\p{L}\\p{M}])\(escaped)\(ending)(?![\\p{L}\\p{M}])"
        }
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        cache.setObject(regex, forKey: term as NSString)
        return regex
    }

    /// Kana and Han.
    private static func isWrittenWithoutSpaces(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x3040...0x30FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0x20000...0x3FFFF: true
        default: false
        }
    }
}
