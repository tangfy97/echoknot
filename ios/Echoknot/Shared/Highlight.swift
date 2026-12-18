import SwiftUI

enum Highlight {
    /// `text` with each word in `terms` marked, including short inflections that start with it
    /// (fiets → fietsen, fietsje) but not longer words built on it (regen → regenachtige).
    static func attributed(_ text: String, terms: [String], spoken: NSRange? = nil) -> AttributedString {
        var result = AttributedString(text)
        let sortedTerms = Set(terms.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) })
            .filter { !$0.isEmpty }
            .sorted { $0.count > $1.count }
        for term in sortedTerms {
            let pattern = "(?<![\\p{L}\\p{M}])\(NSRegularExpression.escapedPattern(for: term))[\\p{L}\\p{M}'’-]{0,4}(?![\\p{L}\\p{M}])"
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                guard let range = Range(match.range, in: text),
                      let lower = AttributedString.Index(range.lowerBound, within: result),
                      let upper = AttributedString.Index(range.upperBound, within: result) else { continue }
                result[lower..<upper].backgroundColor = Color.highlight
                result[lower..<upper].foregroundColor = Color.highlightInk
            }
        }
        // The word being read aloud, on top of the knots' marks.
        if let spoken, let range = Range(spoken, in: text),
           let lower = AttributedString.Index(range.lowerBound, within: result),
           let upper = AttributedString.Index(range.upperBound, within: result) {
            result[lower..<upper].backgroundColor = Color.clay
            result[lower..<upper].foregroundColor = Color.onAccent
        }
        return result
    }
}
