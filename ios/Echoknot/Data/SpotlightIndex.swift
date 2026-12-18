import CoreSpotlight
import UniformTypeIdentifiers

/// Saved words in iPhone search: the word, its meaning and example. Tapping a result opens the
/// knot. The index stays on the device.
enum SpotlightIndex {
    static let domain = "knots"

    static func items(for words: [WidgetSnapshot.Word]) -> [CSSearchableItem] {
        words.map { word in
            let attributes = CSSearchableItemAttributeSet(contentType: .text)
            attributes.title = word.word
            attributes.contentDescription = [word.meaning, word.example].compactMap { $0 }.joined(separator: "\n")
            attributes.keywords = [word.term, word.meaning].compactMap { $0 }
            return CSSearchableItem(uniqueIdentifier: word.id, domainIdentifier: domain, attributeSet: attributes)
        }
    }

    private static let builtKey = "spotlightIndexBuilt"

    /// True until the index has been built once on this device.
    static var needsFirstBuild: Bool { !UserDefaults.standard.bool(forKey: builtKey) }

    /// Replaces the index with these words, so edits and deletions show too.
    static func replace(with words: [WidgetSnapshot.Word], index: CSSearchableIndex = .default()) {
        UserDefaults.standard.set(true, forKey: builtKey)
        let items = items(for: words)
        index.deleteSearchableItems(withDomainIdentifiers: [domain]) { _ in
            guard !items.isEmpty else { return }
            index.indexSearchableItems(items)
        }
    }
}
