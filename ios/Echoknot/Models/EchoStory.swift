import Foundation

struct EchoStory: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var language: String
    var sourceStory: String
    var englishStory: String
    var selectedWordIDs: [String]
    var selectedWords: [String]
    var createdAt: Int64

    var combinedStory: String {
        if englishStory.isEmpty {
            return sourceStory
        }
        return "\(sourceStory)\n\nEnglish:\n\(englishStory)"
    }
}
