import Foundation
@testable import Echoknot

enum TestFixtures {
    static func word(
        id: String = UUID().uuidString,
        word: String,
        translation: String = "translation",
        sample: String? = nil,
        sampleTranslation: String? = nil,
        context: String? = nil,
        language: String = "Dutch",
        createdAt: Int64,
        tags: [String] = [],
        grammar: WordGrammarInfo? = nil
    ) -> WordEntry {
        WordEntry(
            id: id,
            word: word,
            translation: translation,
            sampleUsage: sample,
            sampleUsageTranslation: sampleTranslation,
            context: context,
            language: language,
            createdAt: createdAt,
            tags: tags,
            grammar: grammar,
            aiExpansion: nil
        )
    }

    static func state(
        vocab: [WordEntry],
        settings: AppSettings = .default,
        recentEchos: [EchoStory] = [],
        favoriteEchos: [EchoStory] = []
    ) -> PersistedState {
        PersistedState(
            vocab: vocab,
            settings: settings,
            recentEchos: recentEchos,
            favoriteEchos: favoriteEchos
        )
    }
}

func isolatedUserDefaults() -> UserDefaults {
    let suiteName = "echoknot.tests.\(UUID().uuidString)"
    guard let defaults = UserDefaults(suiteName: suiteName) else {
        fatalError("Failed to create isolated UserDefaults suite")
    }
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
}

func withTemporaryDirectory(_ body: (URL) throws -> Void) throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("echoknot-tests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: url) }
    try body(url)
}

extension AIGateway {
    /// Never touches the network; every call fails as if offline.
    static let offlineStub = AIGateway(
        enrich: { _, _, _, _ in throw AIRequestError.offline },
        generateEcho: { _, _, _, _, _ in throw AIRequestError.offline },
        fetchQuota: { throw AIRequestError.offline }
    )
}
