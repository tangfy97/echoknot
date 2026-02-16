import Foundation

enum EchoSelectionEngine {
    static func entriesByID(_ entries: [WordEntry]) -> [String: WordEntry] {
        Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
    }

    static func selectedWords(from selectedIDs: Set<String>, orderedEntries: [WordEntry]) -> [WordEntry] {
        orderedEntries.filter { selectedIDs.contains($0.id) }
    }

    static func selectedLanguages(from selectedWords: [WordEntry]) -> Set<String> {
        Set(selectedWords.map(\.language))
    }

    static func activeSelectionLanguage(from selectedWords: [WordEntry]) -> String? {
        let languages = selectedLanguages(from: selectedWords)
        guard languages.count == 1 else { return nil }
        return languages.first
    }

    static func hasMixedLanguageSelection(from selectedWords: [WordEntry]) -> Bool {
        selectedLanguages(from: selectedWords).count > 1
    }

    static func toggleSelection(
        id: String,
        selected: Set<String>,
        entriesByID: [String: WordEntry],
        activeLanguage: String?,
        hasMixedLanguageSelection: Bool
    ) -> Set<String> {
        guard let entry = entriesByID[id] else { return selected }

        var next = selected
        if next.contains(id) {
            next.remove(id)
            return next
        }

        if let activeLanguage, entry.language != activeLanguage {
            return next
        }
        if hasMixedLanguageSelection {
            return next
        }

        next.insert(id)
        return next
    }

    static func singleLanguageSelection(
        from candidates: [WordEntry],
        limit: Int,
        preferredLanguage: String? = nil
    ) -> Set<String> {
        guard !candidates.isEmpty else { return [] }

        let selectedLanguage: String
        if let preferredLanguage,
           candidates.contains(where: { $0.language == preferredLanguage }) {
            selectedLanguage = preferredLanguage
        } else {
            selectedLanguage = candidates[0].language
        }

        return Set(
            candidates
                .filter { $0.language == selectedLanguage }
                .prefix(limit)
                .map(\.id)
        )
    }

    static func topAnchors(from entries: [WordEntry], limit: Int = 3) -> [String] {
        let counts = entries.reduce(into: [String: Int]()) { partial, entry in
            let anchor = UIHelpers.getAnchor(entry)
            if anchor == "No anchor" { return }
            partial[anchor, default: 0] += 1
        }

        return counts
            .sorted { $0.value > $1.value }
            .prefix(limit)
            .map(\.key)
    }
}
