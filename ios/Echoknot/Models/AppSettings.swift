import Foundation

enum AppLanguagePreference: String, Codable, CaseIterable, Sendable {
    case system
    case en
    case zhCN = "zh-CN"
    case zhTW = "zh-TW"
}

struct AppSettings: Codable, Equatable, Sendable {
    var targetLanguage: String
    var aiQuotaExceeded: Bool
    var showRecentPreview: Bool
    var onboardingSeen: Bool
    var showStoryCard: Bool
    var reliabilityNotesSeen: Bool
    var appLanguage: AppLanguagePreference

    static let `default` = AppSettings(
        targetLanguage: "Dutch",
        aiQuotaExceeded: false,
        showRecentPreview: true,
        onboardingSeen: false,
        showStoryCard: true,
        reliabilityNotesSeen: false,
        appLanguage: .system
    )
}

struct PersistedState: Codable, Equatable, Sendable {
    var vocab: [WordEntry]
    var settings: AppSettings
    var recentEchos: [EchoStory]
    var favoriteEchos: [EchoStory]

    init(
        vocab: [WordEntry],
        settings: AppSettings,
        recentEchos: [EchoStory] = [],
        favoriteEchos: [EchoStory] = []
    ) {
        self.vocab = vocab
        self.settings = settings
        self.recentEchos = recentEchos
        self.favoriteEchos = favoriteEchos
    }

    private enum CodingKeys: String, CodingKey {
        case vocab
        case settings
        case recentEchos
        case favoriteEchos
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        vocab = try container.decodeIfPresent([WordEntry].self, forKey: .vocab) ?? []
        settings = try container.decodeIfPresent(AppSettings.self, forKey: .settings) ?? .default
        recentEchos = try container.decodeIfPresent([EchoStory].self, forKey: .recentEchos) ?? []
        favoriteEchos = try container.decodeIfPresent([EchoStory].self, forKey: .favoriteEchos) ?? []
    }

    static let `default` = PersistedState(vocab: [], settings: .default, recentEchos: [], favoriteEchos: [])
}
