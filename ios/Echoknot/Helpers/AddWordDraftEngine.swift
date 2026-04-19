import Foundation

enum AddWordDraftEngine {
    static func canCapture(word: String, translation: String, isAutoFilling: Bool) -> Bool {
        !word.isEmpty && !(translation.isEmpty && !isAutoFilling)
    }

    static func buildDraft(
        word: String,
        translation: String,
        isAutoFilling: Bool,
        sampleUsage: String,
        sampleUsageTranslation: String,
        context: String,
        language: String,
        tags: [String] = [],
        grammar: WordGrammarInfo? = nil
    ) -> WordDraft? {
        guard canCapture(word: word, translation: translation, isAutoFilling: isAutoFilling) else { return nil }

        return WordDraft(
            word: word,
            translation: translation.isEmpty ? "..." : translation,
            sampleUsage: sampleUsage,
            sampleUsageTranslation: sampleUsageTranslation,
            context: context,
            language: language,
            tags: tags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty },
            grammar: grammar?.normalized(for: language)
        )
    }

    static func applyHint(_ hint: String, to context: String) -> String {
        let trimmedContext = context.trimmingCharacters(in: .whitespacesAndNewlines)

        // Toggle: if hint is already present, remove it cleanly
        if trimmedContext.contains(hint) {
            let parts = trimmedContext
                .components(separatedBy: " · ")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty && $0 != hint }
            return parts.joined(separator: " · ")
        }

        // Not present: append
        if trimmedContext.isEmpty {
            return hint
        }
        return trimmedContext + " · " + hint
    }
}
