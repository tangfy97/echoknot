import Foundation

enum AppLanguagePreference: String, Codable, CaseIterable {
    case system
    case en
    case zhCN = "zh-CN"
    case zhTW = "zh-TW"
}

struct AppSettings: Codable, Equatable {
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

struct PersistedState: Codable {
    var vocab: [WordEntry]
    var settings: AppSettings

    static let `default` = PersistedState(vocab: [], settings: .default)
}
