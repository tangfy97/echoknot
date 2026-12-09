import SwiftUI

// MARK: Labels

extension WordPartOfSpeech {
    var label: String {
        switch self {
        case .noun: String(localized: "Noun")
        case .verb: String(localized: "Verb")
        case .adjective: String(localized: "Adjective")
        case .adverb: String(localized: "Adverb")
        case .pronoun: String(localized: "Pronoun")
        case .preposition: String(localized: "Preposition")
        case .conjunction: String(localized: "Conjunction")
        case .determiner: String(localized: "Determiner")
        case .interjection: String(localized: "Interjection")
        case .numeral: String(localized: "Numeral")
        case .particle: String(localized: "Particle")
        case .phrase: String(localized: "Phrase")
        case .other: String(localized: "Other")
        }
    }
}

extension WordGrammarField {
    var label: String {
        switch self {
        case .plural: String(localized: "Plural")
        case .diminutive: String(localized: "Diminutive")
        case .present: String(localized: "Present")
        case .past: String(localized: "Past")
        case .pastParticiple: String(localized: "Past participle")
        case .comparative: String(localized: "Comparative")
        case .superlative: String(localized: "Superlative")
        }
    }

    /// The forms worth asking for, by part of speech.
    static func fields(for partOfSpeech: WordPartOfSpeech?, language: LearningLanguage) -> [WordGrammarField] {
        switch partOfSpeech {
        case .noun: language == .dutch ? [.plural, .diminutive] : [.plural]
        case .verb: [.present, .past, .pastParticiple]
        case .adjective: [.comparative, .superlative]
        default: []
        }
    }
}

extension LearningLanguage {
    /// Articles to choose from for a noun, if the language has a small set.
    var articles: [String] {
        switch self {
        case .dutch: ["de", "het"]
        case .german: ["der", "die", "das"]
        case .french: ["le", "la", "l'"]
        case .spanish: ["el", "la"]
        case .italian: ["il", "lo", "la", "l'"]
        case .portuguese: ["o", "a"]
        case .norwegian: ["en", "ei", "et"]
        case .swedish: ["en", "ett"]
        default: []
        }
    }
}

extension ProficiencyLevel {
    var label: String {
        switch self {
        case .beginnerA2: String(localized: "Beginner (A2)")
        case .intermediateB1B2: String(localized: "Intermediate (B1–B2)")
        case .advancedC1: String(localized: "Advanced (C1)")
        }
    }
}

extension String {
    /// Keyboard quotes as typographic ones, for text AI writes: 'de' → ‘de’, it's → it’s.
    var typographicQuotes: String {
        var result = ""
        var previous: Character?
        for character in self {
            let opens = previous.map { $0.isWhitespace || "([{“‘".contains($0) } ?? true
            switch character {
            case "'": result.append(opens ? "‘" : "’")
            case "\"": result.append(opens ? "“" : "”")
            default: result.append(character)
            }
            previous = character
        }
        return result
    }
}

// MARK: Highlighting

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

    /// `text` with its marks as a `Text` that `.markedWords()` draws with rounded corners. A term
    /// in `links` opens that knot: through `.markedWords(frames:open:)` from iOS 18, as a link
    /// (`Highlight.knotURL`) before.
    static func text(_ text: String, terms: [String], spoken: NSRange? = nil, links: [String: String] = [:]) -> Text {
        guard #available(iOS 18.0, *) else {
            var attributed = attributed(text, terms: terms, spoken: spoken)
            for (range, term) in termRanges(in: text, terms: terms) {
                guard let id = links[term], let lower = AttributedString.Index(range.lowerBound, within: attributed),
                      let upper = AttributedString.Index(range.upperBound, within: attributed) else { continue }
                attributed[lower..<upper].link = knotURL(id)
            }
            return Text(attributed)
        }
        // Cut the text into plain and marked pieces; the spoken word wins where they overlap.
        var marks: [(range: Range<String.Index>, mark: WordMark, link: String?)] = termRanges(in: text, terms: terms)
            .map { ($0.range, .knot, links[$0.term]) }
        if let spoken, let range = Range(spoken, in: text) {
            marks = marks.flatMap { piece -> [(range: Range<String.Index>, mark: WordMark, link: String?)] in
                guard piece.range.overlaps(range) else { return [piece] }
                var kept: [(range: Range<String.Index>, mark: WordMark, link: String?)] = []
                if piece.range.lowerBound < range.lowerBound { kept.append((piece.range.lowerBound..<range.lowerBound, .knot, piece.link)) }
                if range.upperBound < piece.range.upperBound { kept.append((range.upperBound..<piece.range.upperBound, .knot, piece.link)) }
                return kept
            }
            marks.append((range, .spoken, nil))
        }
        marks.sort { $0.range.lowerBound < $1.range.lowerBound }

        var result = Text(verbatim: "")
        var cursor = text.startIndex
        for piece in marks where piece.range.lowerBound >= cursor {
            if cursor < piece.range.lowerBound {
                result = result + Text(verbatim: String(text[cursor..<piece.range.lowerBound]))
            }
            var word = Text(verbatim: String(text[piece.range]))
                .foregroundStyle(piece.mark == .spoken ? Color.onAccent : Color.highlightInk)
                .customAttribute(piece.mark)
            if let id = piece.link {
                word = word.customAttribute(WordLink(knotID: id))
            }
            result = result + word
            cursor = piece.range.upperBound
        }
        if cursor < text.endIndex {
            result = result + Text(verbatim: String(text[cursor...]))
        }
        return result
    }

    /// Where each term (and its short inflections) appears in `text`, longest terms first.
    private static func termRanges(in text: String, terms: [String]) -> [(range: Range<String.Index>, term: String)] {
        let sortedTerms = Set(terms.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) })
            .filter { !$0.isEmpty }
            .sorted { $0.count > $1.count }
        var found: [(range: Range<String.Index>, term: String)] = []
        for term in sortedTerms {
            let pattern = "(?<![\\p{L}\\p{M}])\(NSRegularExpression.escapedPattern(for: term))[\\p{L}\\p{M}'’-]{0,4}(?![\\p{L}\\p{M}])"
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                guard let range = Range(match.range, in: text), !found.contains(where: { $0.range.overlaps(range) }) else { continue }
                found.append((range, term))
            }
        }
        return found
    }

    /// The link a marked word in a story carries.
    static func knotURL(_ id: String) -> URL {
        var components = URLComponents()
        components.scheme = "echoknot-knot"
        components.path = id
        return components.url ?? URL(fileURLWithPath: "/")
    }

    /// The knot a marked word's link names.
    static func knotID(from url: URL) -> String? {
        url.scheme == "echoknot-knot" ? url.path(percentEncoded: false) : nil
    }
}

// MARK: Streak

enum Streak {
    /// Consecutive days with at least one new knot, ending today or yesterday.
    static func days(for knots: [Knot], now: Date = .now, calendar: Calendar = .current) -> Int {
        let days = Set(knots.map { calendar.startOfDay(for: $0.createdAt) })
        var day = calendar.startOfDay(for: now)
        if !days.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day), days.contains(yesterday) else { return 0 }
            day = yesterday
        }
        var count = 0
        while days.contains(day) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }
}

// MARK: Views

struct PartOfSpeechLabel: View {
    let partOfSpeech: WordPartOfSpeech

    var body: some View {
        Text(partOfSpeech.label)
            .font(.caption.weight(.medium))
            .foregroundStyle(Color.partOfSpeech(partOfSpeech))
    }
}

/// One knot in a list: word, meaning, part of speech.
struct KnotRow: View {
    let knot: Knot
    var isFilling = false
    /// Rows outside a List draw their own disclosure chevron.
    var showsChevron = false
    /// Long lists leave it to the knot's page.
    var showsPartOfSpeech = true

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(knot.displayWord)
                    .font(.knotWord)
                    .foregroundStyle(Color.ink)
                Group {
                    if knot.needsMeaning {
                        Text(isFilling ? "Filling in…" : "No meaning yet").italic()
                    } else {
                        Text(knot.translation).lineLimit(1)
                    }
                }
                .font(.subheadline)
                .foregroundStyle(Color.muted)
            }
            Spacer(minLength: 8)
            if isFilling {
                ProgressView()
            } else if showsPartOfSpeech, let partOfSpeech = knot.partOfSpeech {
                PartOfSpeechLabel(partOfSpeech: partOfSpeech)
            }
            if showsChevron {
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color(uiColor: .tertiaryLabel))
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// Lays children out in rows, wrapping when a row is full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let height = rows.last.map { $0.y + $0.height } ?? 0
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                // Centered in the row, so a control beside capsules of another height lines up.
                let y = bounds.minY + row.y + (row.height - size.height) / 2
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
        }
    }

    private struct Row {
        var indices: [Int] = []
        var y: CGFloat
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows = [Row(y: 0)]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            var row = rows[rows.count - 1]
            if !row.indices.isEmpty, row.width + spacing + size.width > width {
                let y = row.y + row.height + spacing
                rows.append(Row(y: y))
                row = rows[rows.count - 1]
            }
            row.width += (row.indices.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
            rows[rows.count - 1] = row
        }
        return rows
    }
}

// MARK: Listening

/// Reads a word or sentence aloud, a little slower: the device's voice, or the chosen natural
/// voice with Premium. While a natural reading is on its way, the speaker gives way to a spinner.
struct SpeakButton: View {
    let text: String
    let language: LearningLanguage
    let id: String

    private var speaker: Speaker { .shared }

    var body: some View {
        let speaking = speaker.isSpeaking(id)
        Button {
            if speaking {
                speaker.stop()
            } else {
                speaker.speak(text, language: language, id: id, rate: Speaker.slowRate)
            }
        } label: {
            ZStack {
                if speaking && speaker.isPreparing {
                    ProgressView()
                } else {
                    Image(systemName: speaking ? "speaker.wave.2.fill" : "speaker.wave.2")
                        .foregroundStyle(Color.clay)
                }
            }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(speaking ? "Stop" : "Listen")
    }
}

/// The story's play label: a spinner in place of the symbol while a natural reading loads.
struct ListenLabel: View {
    let title: LocalizedStringKey
    let systemImage: String
    let isLoading: Bool

    var body: some View {
        Label {
            Text(title)
        } icon: {
            if isLoading {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: systemImage)
            }
        }
        .font(.subheadline.weight(.semibold))
    }
}

// MARK: Environment

private struct OpenCaptureKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

private struct RequestAIConsentKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

private struct ShowPaywallKey: EnvironmentKey {
    static let defaultValue: (PremiumFeature?) -> Void = { _ in }
}

extension EnvironmentValues {
    /// Opens the Capture sheet.
    var openCapture: () -> Void {
        get { self[OpenCaptureKey.self] }
        set { self[OpenCaptureKey.self] = newValue }
    }

    /// Shows the Premium paywall, opening on the feature that led there.
    var showPaywall: (PremiumFeature?) -> Void {
        get { self[ShowPaywallKey.self] }
        set { self[ShowPaywallKey.self] = newValue }
    }

    /// Shows the AI consent sheet.
    var requestAIConsent: () -> Void {
        get { self[RequestAIConsentKey.self] }
        set { self[RequestAIConsentKey.self] = newValue }
    }
}

extension Error {
    /// What to tell the learner when something fails.
    var userMessage: String {
        (self as? LocalizedError)?.errorDescription ?? String(localized: "That didn't work. Try again.")
    }
}
