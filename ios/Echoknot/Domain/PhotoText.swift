import CoreGraphics
import Foundation
import NaturalLanguage

/// The words in a photo: where each one is, and the sentence it's in. Lines that run on are read
/// as one text, so a sentence keeps all of itself and a word split at a line's end is one word.
struct PhotoText: Sendable {
    /// A rectangle on the photo, in pixels from the top left, turned with the text.
    struct Box: Equatable, Sendable {
        var center: CGPoint
        var size: CGSize
        var angle: CGFloat = 0

        var left: CGFloat { center.x - size.width / 2 }
        var right: CGFloat { center.x + size.width / 2 }

        /// How far `point` is from the box; 0 inside it.
        func distance(to point: CGPoint) -> CGFloat {
            let dx = point.x - center.x, dy = point.y - center.y
            let x = abs(dx * cos(angle) + dy * sin(angle)) - size.width / 2
            let y = abs(dy * cos(angle) - dx * sin(angle)) - size.height / 2
            return hypot(max(x, 0), max(y, 0))
        }
    }

    /// One line as it was recognized.
    struct Line {
        var text: String
        var box: Box
        /// Where some of its characters are.
        var part: (Range<String.Index>) -> Box?
    }

    struct Token: Identifiable, Equatable, Sendable {
        var id: Int
        /// The word to save: without an elided article, and without the capital that a sentence or
        /// a sign gave it.
        var word: String
        /// The sentence it's in; nil when the word stands alone.
        var sentence: String?
        /// One box, or two for a word split over two lines.
        var boxes: [Box]
        fileprivate var paragraph: Int
        /// Its place in the paragraph, in characters.
        fileprivate var range: Range<Int>
    }

    let language: LearningLanguage
    let tokens: [Token]
    /// The lines that hold words: a price alone isn't one.
    let lines: [Box]
    private let paragraphs: [String]

    init(lines: [Line], language: LearningLanguage) {
        self.language = language
        self.lines = lines.filter { $0.text.contains(where: \.isLetter) }.map(\.box)
        var tokens: [Token] = []
        var paragraphs: [String] = []
        for group in Self.paragraphs(of: lines, language: language) {
            let paragraph = Paragraph(lines: group, spaced: language.writesSpaces)
            for found in paragraph.words(language: language) {
                let boxes = paragraph.boxes(for: found.range)
                guard !boxes.isEmpty else { continue }
                tokens.append(Token(
                    id: tokens.count,
                    word: found.word,
                    sentence: found.sentence,
                    boxes: boxes,
                    paragraph: paragraphs.count,
                    range: found.range
                ))
            }
            paragraphs.append(paragraph.text)
        }
        self.tokens = tokens
        self.paragraphs = paragraphs
    }

    /// The word nearest to `point`, no farther than `reach`.
    func token(at point: CGPoint, reach: CGFloat) -> Token? {
        tokens
            .map { token in (token, token.boxes.map { $0.distance(to: point) }.min() ?? .infinity) }
            .filter { $0.1 <= reach }
            .min { $0.1 < $1.1 }?.0
    }

    // MARK: Saved words

    /// The words that are knots already, by token.
    func saved(in knots: [Knot]) -> [Token.ID: String] {
        var single: [String: String] = [:]
        var inside: [(form: String, id: String)] = []
        let own = knots.filter { $0.language == language }
        // A word that is a knot itself comes before another knot's form that looks the same.
        for knot in own where language.writesSpaces { single[knot.word.lowercased()] = knot.id }
        for knot in own {
            for form in knot.textForms {
                let form = form.lowercased()
                if !language.writesSpaces || form.contains(where: \.isWhitespace) {
                    inside.append((form, knot.id))
                } else if single[form] == nil {
                    single[form] = knot.id
                }
            }
        }

        var found: [Token.ID: String] = [:]
        for token in tokens {
            if let id = Self.knot(for: token.word.lowercased(), in: single, language: language) { found[token.id] = id }
        }
        // Phrases, and words in text written without spaces, which may be cut elsewhere.
        for (index, paragraph) in paragraphs.enumerated() {
            let text = paragraph.lowercased()
            // Lowercasing can change a text's length, and then its places no longer match.
            guard text.count == paragraph.count else { continue }
            let own = tokens.filter { $0.paragraph == index }
            for (form, id) in inside {
                var start = text.startIndex
                while let range = text.range(of: form, range: start..<text.endIndex) {
                    start = range.upperBound
                    let place = text.distance(from: text.startIndex, to: range.lowerBound)..<text.distance(from: text.startIndex, to: range.upperBound)
                    let covered = own.filter { $0.range.overlaps(place) }
                    // Whole words only, so 自行 isn't found in 自行车.
                    guard covered.first?.range.lowerBound == place.lowerBound, covered.last?.range.upperBound == place.upperBound else { continue }
                    for token in covered { found[token.id] = id }
                }
            }
        }
        return found
    }

    /// The knot a word in running text belongs to: as written, or with an everyday ending. The
    /// whole wordbook is looked through, so only endings the language really adds count.
    private static func knot(for word: String, in forms: [String: String], language: LearningLanguage) -> String? {
        if let id = forms[word] { return id }
        if language == .korean {
            // Particles are written onto the word: 자전거를.
            for length in 1...3 where word.count - length >= 2 {
                if let id = forms[String(word.dropLast(length))] { return id }
            }
            return nil
        }
        for ending in language.commonEndings where word.count - ending.count > 2 && word.hasSuffix(ending) {
            if let id = forms[String(word.dropLast(ending.count))] { return id }
        }
        return nil
    }

    // MARK: Paragraphs

    /// Lines that run on into each other. A menu's or a sign's lines stay apart: a line only runs on
    /// when it fills its column and the next doesn't begin anew.
    private static func paragraphs(of lines: [Line], language: LearningLanguage) -> [[Line]] {
        var groups: [[Line]] = []
        for line in lines {
            if let last = groups.last?.last, runsOn(last, to: line), !beginsAnew(line, after: last, language: language) {
                groups[groups.count - 1].append(line)
            } else {
                groups.append([line])
            }
        }
        return groups
    }

    /// A capital in the middle of a sentence starts the next dish on a menu. Not in German, where
    /// any noun has one, nor in capitals throughout.
    private static func beginsAnew(_ line: Line, after last: Line, language: LearningLanguage) -> Bool {
        guard language != .german, line.text.first?.isUppercase == true, last.text != last.text.uppercased() else { return false }
        return !".!?…:;,\"”’)".contains(last.text.last ?? ".")
    }

    private static func runsOn(_ line: Line, to next: Line) -> Bool {
        let height = max(line.box.size.height, 1)
        let step = next.box.center.y - line.box.center.y
        let widest = max(line.box.size.width, next.box.size.width)
        return (0.7...1.4).contains(next.box.size.height / height)
            && step > height * 0.5 && step < height * 2.2
            && abs(line.box.left - next.box.left) < height * 2
            && line.box.right > next.box.right - widest * 0.2
    }
}

/// Lines joined into one text, with the way back from its characters to the photo.
private struct Paragraph {
    let text: String
    /// Each line's characters: where they start in the text, and how many were kept.
    private let parts: [(start: Int, count: Int, line: PhotoText.Line)]

    init(lines: [PhotoText.Line], spaced: Bool) {
        var text = ""
        var parts: [(start: Int, count: Int, line: PhotoText.Line)] = []
        for (index, line) in lines.enumerated() {
            var kept = line.text
            var joint = spaced ? " " : ""
            // "fiets-" / "pad" is one word split at the line's end.
            if spaced, index + 1 < lines.count, kept.count > 1, kept.last == "-", lines[index + 1].text.first?.isLowercase == true {
                kept.removeLast()
                joint = ""
            }
            parts.append((text.count, kept.count, line))
            text += kept
            if index + 1 < lines.count { text += joint }
        }
        self.text = text
        self.parts = parts
    }

    func boxes(for range: Range<Int>) -> [PhotoText.Box] {
        parts.compactMap { part in
            let lower = max(range.lowerBound, part.start), upper = min(range.upperBound, part.start + part.count)
            guard lower < upper else { return nil }
            let text = part.line.text
            let start = text.index(text.startIndex, offsetBy: lower - part.start)
            return part.line.part(start..<text.index(start, offsetBy: upper - lower))
        }
    }

    func words(language: LearningLanguage) -> [(word: String, sentence: String?, range: Range<Int>)] {
        let tag = NLLanguage(rawValue: language.rawValue)
        let sentences = NLTokenizer(unit: .sentence)
        sentences.string = text
        sentences.setLanguage(tag)
        let words = NLTokenizer(unit: .word)
        words.string = text
        words.setLanguage(tag)

        var found: [(word: String, sentence: String?, range: Range<Int>)] = []
        sentences.enumerateTokens(in: text.startIndex..<text.endIndex) { sentenceRange, _ in
            let sentence = text[sentenceRange].trimmingCharacters(in: .whitespacesAndNewlines)
            var isFirst = true
            words.enumerateTokens(in: sentenceRange) { range, _ in
                let raw = String(text[range])
                guard raw.contains(where: \.isLetter) else { return true }
                let word = language.asSaved(raw, startsSentence: isFirst)
                isFirst = false
                let start = text.distance(from: text.startIndex, to: range.lowerBound)
                found.append((word, sentence == raw ? nil : sentence, start..<(start + raw.count)))
                return true
            }
            return true
        }
        return found
    }
}

extension LearningLanguage {
    /// Chinese and Japanese are written without spaces between words.
    var writesSpaces: Bool { self != .chinese && self != .japanese }

    /// Endings a word often takes in running text, longest first.
    fileprivate var commonEndings: [String] {
        switch self {
        case .dutch: ["en", "je", "e", "s", "n", "t"]
        case .german: ["en", "er", "es", "em", "e", "n", "s", "t"]
        case .norwegian: ["ene", "en", "et", "er", "a", "e", "n", "r", "t"]
        case .swedish: ["arna", "erna", "orna", "ar", "er", "or", "en", "et", "na", "a", "n", "r", "t"]
        case .english: ["ing", "'s", "’s", "ed", "es", "s"]
        case .french: ["es", "e", "s", "x"]
        case .spanish, .portuguese: ["es", "s"]
        case .italian, .korean, .chinese, .japanese: []
        }
    }

    /// A word as it goes into the wordbook, from how it stood in a text: l'église → église,
    /// KAAS → kaas, and De at the start of a sentence → de. German nouns keep their capital.
    fileprivate func asSaved(_ raw: String, startsSentence: Bool) -> String {
        var word = raw
        if self == .french || self == .italian, let mark = word.firstIndex(where: { $0 == "'" || $0 == "’" }) {
            let article = word[..<mark].lowercased()
            let rest = word[word.index(after: mark)...]
            let elided: Set<String> = ["l", "d", "j", "m", "t", "s", "n", "c", "qu", "un", "dell", "nell", "all", "dall", "sull", "quest", "quell"]
            if elided.contains(article), rest.count > 1 { word = String(rest) }
        }
        let locale = Locale(identifier: rawValue)
        if word.count > 1, word == word.uppercased(with: locale), word != word.lowercased(with: locale) {
            word = word.lowercased(with: locale)
            return self == .german ? word.prefix(1).uppercased(with: locale) + word.dropFirst() : word
        }
        if startsSentence, self != .german, !(self == .english && word == "I") {
            return word.prefix(1).lowercased(with: locale) + word.dropFirst()
        }
        return word
    }
}
