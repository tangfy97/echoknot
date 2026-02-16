import Foundation

struct WordEntry: Identifiable, Codable, Equatable, Sendable {
    struct AIExpansion: Codable, Equatable, Sendable {
        var exampleSentence: String
        var etymology: String?
        var synonyms: [String]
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
    var aiExpansion: AIExpansion?
}

struct WordDraft: Sendable {
    var word: String
    var translation: String
    var sampleUsage: String
    var sampleUsageTranslation: String
    var context: String
    var language: String
    var tags: [String]
}
