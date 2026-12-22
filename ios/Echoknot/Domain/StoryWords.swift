import Foundation

/// The words Echo offers for the next story.
enum StoryWords {
    static let minimum = 3
    static let maximum = 8
    static let offered = 5

    /// The language to write in: the one being learned, or the one with the most words when that
    /// has too few for a story. Nil until some language has enough.
    static func language(knots: [Knot], learning: LearningLanguage) -> LearningLanguage? {
        let counts = Dictionary(grouping: knots.filter { !$0.needsMeaning }, by: \.language).mapValues(\.count)
        if counts[learning, default: 0] >= minimum { return learning }
        return counts.filter { $0.value >= minimum }.max { ($0.value, $1.key.rawValue) < ($1.value, $0.key.rawValue) }?.key
    }

    /// The words to start with: those in the fewest stories first, then the newest.
    static func pick(knots: [Knot], echoes: [Echo], learning: LearningLanguage) -> [String] {
        guard let language = language(knots: knots, learning: learning) else { return [] }
        return Array(ready(knots, in: language, echoes: echoes).prefix(offered)).map(\.id)
    }

    /// Other words for `current`, as many as there were: any not chosen now, those in the fewest
    /// stories first; a few of the current ones only when there's nothing else.
    static func shuffle(_ current: [String], knots: [Knot], echoes: [Echo], in language: LearningLanguage) -> [String] {
        let count = min(maximum, max(current.count, offered))
        let ranked = ready(knots.shuffled(), in: language, echoes: echoes, newestFirst: false)
        let others = ranked.filter { !current.contains($0.id) }
        let kept = ranked.filter { current.contains($0.id) }
        return Array((others + kept).prefix(count)).map(\.id)
    }

    private static func ready(_ knots: [Knot], in language: LearningLanguage, echoes: [Echo], newestFirst: Bool = true) -> [Knot] {
        var uses: [String: Int] = [:]
        for id in echoes.flatMap(\.knotIDs) { uses[id, default: 0] += 1 }
        let order = newestFirst ? knots.sorted { $0.createdAt > $1.createdAt } : knots
        return order.enumerated()
            .filter { $0.element.language == language && !$0.element.needsMeaning }
            .sorted { (uses[$0.element.id, default: 0], $0.offset) < (uses[$1.element.id, default: 0], $1.offset) }
            .map(\.element)
    }
}
