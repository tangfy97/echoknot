import Foundation

// 1.x model, read only to migrate old data. See Data/LegacyMigration.swift.
struct WordEntry: Identifiable, Codable, Equatable, Sendable {
    struct AIExpansion: Codable, Equatable, Sendable {
        var exampleSentence: String
        var etymology: String?
        var synonyms: [String]
        var grammar: WordGrammarInfo?
        var exampleClauses: [String]

        init(
            exampleSentence: String,
            etymology: String? = nil,
            synonyms: [String] = [],
            grammar: WordGrammarInfo? = nil,
            exampleClauses: [String] = []
        ) {
            self.exampleSentence = exampleSentence
            self.etymology = etymology
            self.synonyms = synonyms
            self.grammar = grammar
            self.exampleClauses = exampleClauses
        }

        private enum CodingKeys: String, CodingKey {
            case exampleSentence
            case etymology
            case synonyms
            case grammar
            case exampleClauses
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            exampleSentence = try container.decodeIfPresent(String.self, forKey: .exampleSentence) ?? ""
            etymology = try container.decodeIfPresent(String.self, forKey: .etymology)
            synonyms = try container.decodeIfPresent([String].self, forKey: .synonyms) ?? []
            grammar = try container.decodeIfPresent(WordGrammarInfo.self, forKey: .grammar)
            exampleClauses = try container.decodeIfPresent([String].self, forKey: .exampleClauses) ?? []
        }
    }

    var id: String
    var word: String
    var translation: String
    var sampleUsage: String?
    var sampleUsageTranslation: String?
    var context: String?
    var language: String
    var createdAt: Int64
    var tags: [String]
    var grammar: WordGrammarInfo?
    var aiExpansion: AIExpansion?

    init(
        id: String,
        word: String,
        translation: String,
        sampleUsage: String?,
        sampleUsageTranslation: String?,
        context: String?,
        language: String,
        createdAt: Int64,
        tags: [String],
        grammar: WordGrammarInfo? = nil,
        aiExpansion: AIExpansion? = nil
    ) {
        self.id = id
        self.word = word
        self.translation = translation
        self.sampleUsage = sampleUsage
        self.sampleUsageTranslation = sampleUsageTranslation
        self.context = context
        self.language = language
        self.createdAt = createdAt
        self.tags = tags
        self.grammar = grammar
        self.aiExpansion = aiExpansion
    }

    var effectiveGrammar: WordGrammarInfo? {
        if let grammar = grammar?.normalized(for: language) {
            return grammar
        }
        return aiExpansion?.grammar?.normalized(for: language)
    }
}

struct WordDraft: Sendable {
    var word: String
    var translation: String
    var sampleUsage: String
    var sampleUsageTranslation: String
    var context: String
    var language: String
    var tags: [String]
    var grammar: WordGrammarInfo?
    /// Details from the auto-fill the user ran while capturing, kept so they need no second AI call.
    var aiExpansion: WordEntry.AIExpansion?

    init(
        word: String,
        translation: String,
        sampleUsage: String,
        sampleUsageTranslation: String,
        context: String,
        language: String,
        tags: [String],
        grammar: WordGrammarInfo? = nil,
        aiExpansion: WordEntry.AIExpansion? = nil
    ) {
        self.word = word
        self.translation = translation
        self.sampleUsage = sampleUsage
        self.sampleUsageTranslation = sampleUsageTranslation
        self.context = context
        self.language = language
        self.tags = tags
        self.grammar = grammar
        self.aiExpansion = aiExpansion
    }
}
