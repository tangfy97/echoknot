import Foundation

/// Words on one side, their meanings on the other, to tie together. Any saved word can come up;
/// nothing is scored, scheduled or kept.
struct TieGame: Equatable {
    struct Pair: Identifiable, Equatable {
        /// The knot's id.
        let id: String
        let word: String
        let meaning: String
    }

    static let minimumPairs = 3

    /// The words, in the order shown.
    let pairs: [Pair]
    /// The meanings, in another order.
    let meanings: [Pair]
    private(set) var tied: Set<String> = []

    var isFinished: Bool { tied.count == pairs.count }

    /// Ties a word to a meaning, both by knot id. False when they don't belong together.
    mutating func tie(word: String, meaning: String) -> Bool {
        guard word == meaning, pairs.contains(where: { $0.id == word }) else { return false }
        tied.insert(word)
        return true
    }

    /// A round of up to `count` words in one language, other words than `last` where there are
    /// enough. Nil with too few words.
    static func round(knots: [Knot], learning: LearningLanguage, count: Int = 5, last: Set<String> = []) -> TieGame? {
        guard let language = StoryWords.language(knots: knots, learning: learning) else { return nil }
        let shuffled = knots.filter { $0.language == language && !$0.needsMeaning }.shuffled()
        var pairs: [Pair] = []
        for knot in shuffled.filter({ !last.contains($0.id) }) + shuffled.filter({ last.contains($0.id) }) {
            guard pairs.count < count else { break }
            let pair = Pair(id: knot.id, word: knot.displayWord, meaning: knot.translation)
            // Two words with one meaning would have two right answers.
            guard !pairs.contains(where: { $0.word.caseInsensitiveCompare(pair.word) == .orderedSame || $0.meaning.caseInsensitiveCompare(pair.meaning) == .orderedSame }) else { continue }
            pairs.append(pair)
        }
        guard pairs.count >= minimumPairs else { return nil }
        pairs.shuffle()
        var meanings = pairs.shuffled()
        // Never the answer straight across, all the way down.
        if meanings == pairs { meanings.append(meanings.removeFirst()) }
        return TieGame(pairs: pairs, meanings: meanings)
    }
}
