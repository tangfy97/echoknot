import Foundation
import SwiftUI

enum AppLanguagePreference: String, Codable, CaseIterable, Sendable {
    case system
    case en
    case zhCN = "zh-CN"
    case zhTW = "zh-TW"
}

enum AppFontScale: String, Codable, CaseIterable, Sendable {
    case standard
    case large
    case largest

    var scaleFactor: CGFloat {
        switch self {
        case .standard:
            return 1.0
        case .large:
            return 1.12
        case .largest:
            return 1.24
        }
    }

    var dynamicTypeSize: DynamicTypeSize {
        switch self {
        case .standard:
            return .large
        case .large:
            return .xLarge
        case .largest:
            return .xxLarge
        }
    }
}

enum AppProficiencyLevel: String, Codable, CaseIterable, Sendable {
    case beginnerA2
    case intermediateB1B2
    case advancedC1

    var cefrLabel: String {
        switch self {
        case .beginnerA2:
            return "A2"
        case .intermediateB1B2:
            return "B1-B2"
        case .advancedC1:
            return "C1"
        }
    }
}

enum AppThemeMode: String, Codable, CaseIterable, Sendable {
    case system
    case light
    case dark

    /// Returns nil for `.system` so SwiftUI follows the device preference automatically.
    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light:  return .light
        case .dark:   return .dark
        }
    }
}

struct AppSettings: Codable, Equatable, Sendable {
    /// Free daily AI auto-fill actions (bolt button in Add Knot).
    static let freeDailyAutoFillLimit: Int = 30
    /// Premium daily AI auto-fill actions.
    static let premiumDailyAutoFillLimit: Int = 200
    /// Free daily Echo generate actions.
    static let freeDailyEchoLimit: Int = 10
    /// Premium daily Echo generate actions.
    static let premiumDailyEchoLimit: Int = 30
    /// Backward-compatible default limit for free-tier contexts and previews.
    static let dailyAutoFillLimit: Int = freeDailyAutoFillLimit
    /// Backward-compatible default limit for free-tier contexts and previews.
    static let dailyEchoLimit: Int = freeDailyEchoLimit

    var targetLanguage: String
    var aiQuotaExceeded: Bool
    var showRecentPreview: Bool
    var onboardingSeen: Bool
    var showStoryCard: Bool
    var reliabilityNotesSeen: Bool
    var hasAcceptedLegalTerms: Bool
    var appLanguage: AppLanguagePreference
    var fontScale: AppFontScale
    var proficiencyLevel: AppProficiencyLevel
    var themeMode: AppThemeMode
    var recentKnotsVisibleCount: Int
    var allKnotsCollapsedCount: Int
    var echoSentenceLimit: Int
    /// Number of AI auto-fill calls made today.
    var dailyAutoFillCount: Int
    /// Number of Echo generate calls made today.
    var dailyEchoCount: Int
    /// Local date string (yyyy-MM-dd) for the day the counters were last reset.
    var dailyAICallDate: String
    /// Consecutive days the user captured at least one knot.
    var streakCount: Int
    /// Local date string (yyyy-MM-dd) for the last day a knot was captured.
    var lastKnotDateString: String
    /// Last time the local state was mutated on this device.
    var lastMutationAtMs: Int64
    /// Last successful cloud sync timestamp.
    var lastCloudSyncAtMs: Int64

    init(
        targetLanguage: String,
        aiQuotaExceeded: Bool,
        showRecentPreview: Bool,
        onboardingSeen: Bool,
        showStoryCard: Bool,
        reliabilityNotesSeen: Bool,
        hasAcceptedLegalTerms: Bool = false,
        appLanguage: AppLanguagePreference,
        fontScale: AppFontScale,
        proficiencyLevel: AppProficiencyLevel,
        themeMode: AppThemeMode,
        recentKnotsVisibleCount: Int,
        allKnotsCollapsedCount: Int,
        echoSentenceLimit: Int,
        dailyAutoFillCount: Int = 0,
        dailyEchoCount: Int = 0,
        dailyAICallDate: String = "",
        streakCount: Int = 0,
        lastKnotDateString: String = "",
        lastMutationAtMs: Int64 = 0,
        lastCloudSyncAtMs: Int64 = 0
    ) {
        self.targetLanguage = targetLanguage
        self.aiQuotaExceeded = aiQuotaExceeded
        self.showRecentPreview = showRecentPreview
        self.onboardingSeen = onboardingSeen
        self.showStoryCard = showStoryCard
        self.reliabilityNotesSeen = reliabilityNotesSeen
        self.hasAcceptedLegalTerms = hasAcceptedLegalTerms
        self.appLanguage = appLanguage
        self.fontScale = fontScale
        self.proficiencyLevel = proficiencyLevel
        self.themeMode = themeMode
        self.recentKnotsVisibleCount = recentKnotsVisibleCount
        self.allKnotsCollapsedCount = allKnotsCollapsedCount
        self.echoSentenceLimit = echoSentenceLimit
        self.dailyAutoFillCount = dailyAutoFillCount
        self.dailyEchoCount = dailyEchoCount
        self.dailyAICallDate = dailyAICallDate
        self.streakCount = streakCount
        self.lastKnotDateString = lastKnotDateString
        self.lastMutationAtMs = lastMutationAtMs
        self.lastCloudSyncAtMs = lastCloudSyncAtMs
    }

    private enum CodingKeys: String, CodingKey {
        case targetLanguage
        case aiQuotaExceeded
        case showRecentPreview
        case onboardingSeen
        case showStoryCard
        case reliabilityNotesSeen
        case hasAcceptedLegalTerms
        case appLanguage
        case fontScale
        case proficiencyLevel
        case themeMode
        case recentKnotsVisibleCount
        case allKnotsCollapsedCount
        case echoSentenceLimit
        case dailyAutoFillCount
        case dailyEchoCount
        case dailyAICallDate
        case streakCount
        case lastKnotDateString
        case lastMutationAtMs
        case lastCloudSyncAtMs
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppSettings.default

        targetLanguage = try container.decodeIfPresent(String.self, forKey: .targetLanguage) ?? defaults.targetLanguage
        aiQuotaExceeded = try container.decodeIfPresent(Bool.self, forKey: .aiQuotaExceeded) ?? defaults.aiQuotaExceeded
        showRecentPreview = try container.decodeIfPresent(Bool.self, forKey: .showRecentPreview) ?? defaults.showRecentPreview
        onboardingSeen = try container.decodeIfPresent(Bool.self, forKey: .onboardingSeen) ?? defaults.onboardingSeen
        showStoryCard = try container.decodeIfPresent(Bool.self, forKey: .showStoryCard) ?? defaults.showStoryCard
        reliabilityNotesSeen = try container.decodeIfPresent(Bool.self, forKey: .reliabilityNotesSeen) ?? defaults.reliabilityNotesSeen
        hasAcceptedLegalTerms = try container.decodeIfPresent(Bool.self, forKey: .hasAcceptedLegalTerms) ?? defaults.hasAcceptedLegalTerms
        appLanguage = try container.decodeIfPresent(AppLanguagePreference.self, forKey: .appLanguage) ?? defaults.appLanguage
        fontScale = try container.decodeIfPresent(AppFontScale.self, forKey: .fontScale) ?? defaults.fontScale
        proficiencyLevel = try container.decodeIfPresent(AppProficiencyLevel.self, forKey: .proficiencyLevel) ?? defaults.proficiencyLevel
        themeMode = try container.decodeIfPresent(AppThemeMode.self, forKey: .themeMode) ?? defaults.themeMode
        recentKnotsVisibleCount = try container.decodeIfPresent(Int.self, forKey: .recentKnotsVisibleCount) ?? defaults.recentKnotsVisibleCount
        allKnotsCollapsedCount = try container.decodeIfPresent(Int.self, forKey: .allKnotsCollapsedCount) ?? defaults.allKnotsCollapsedCount
        echoSentenceLimit = try container.decodeIfPresent(Int.self, forKey: .echoSentenceLimit) ?? defaults.echoSentenceLimit
        dailyAutoFillCount = try container.decodeIfPresent(Int.self, forKey: .dailyAutoFillCount) ?? defaults.dailyAutoFillCount
        dailyEchoCount = try container.decodeIfPresent(Int.self, forKey: .dailyEchoCount) ?? defaults.dailyEchoCount
        dailyAICallDate = try container.decodeIfPresent(String.self, forKey: .dailyAICallDate) ?? defaults.dailyAICallDate
        streakCount = try container.decodeIfPresent(Int.self, forKey: .streakCount) ?? defaults.streakCount
        lastKnotDateString = try container.decodeIfPresent(String.self, forKey: .lastKnotDateString) ?? defaults.lastKnotDateString
        lastMutationAtMs = try container.decodeIfPresent(Int64.self, forKey: .lastMutationAtMs) ?? defaults.lastMutationAtMs
        lastCloudSyncAtMs = try container.decodeIfPresent(Int64.self, forKey: .lastCloudSyncAtMs) ?? defaults.lastCloudSyncAtMs
    }

    static let `default` = AppSettings(
        targetLanguage: "Dutch",
        aiQuotaExceeded: false,
        showRecentPreview: true,
        onboardingSeen: false,
        showStoryCard: true,
        reliabilityNotesSeen: false,
        appLanguage: .system,
        fontScale: .standard,
        proficiencyLevel: .beginnerA2,
        themeMode: .system,
        recentKnotsVisibleCount: 1,
        allKnotsCollapsedCount: 5,
        echoSentenceLimit: 5,
        dailyAutoFillCount: 0,
        dailyEchoCount: 0,
        dailyAICallDate: "",
        streakCount: 0,
        lastKnotDateString: "",
        lastMutationAtMs: 0,
        lastCloudSyncAtMs: 0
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

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(vocab, forKey: .vocab)
        try container.encode(settings, forKey: .settings)
        try container.encode(recentEchos, forKey: .recentEchos)
        try container.encode(favoriteEchos, forKey: .favoriteEchos)
    }

    static let `default` = PersistedState(
        vocab: [],
        settings: .default,
        recentEchos: [],
        favoriteEchos: []
    )
}

// MARK: - DailyQuote

struct DailyQuote: Codable, Sendable {
    let quote: String
    let attribution: String
    let translation: String

    init(quote: String, attribution: String, translation: String) {
        self.quote = quote
        self.attribution = attribution
        self.translation = translation
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        quote       = try c.decodeIfPresent(String.self, forKey: .quote)       ?? ""
        attribution = try c.decodeIfPresent(String.self, forKey: .attribution) ?? ""
        translation = try c.decodeIfPresent(String.self, forKey: .translation) ?? ""
    }

    private enum CodingKeys: String, CodingKey {
        case quote, attribution, translation
    }

    // MARK: UserDefaults cache

    private static let quoteKey = "echoknot.dailyQuote.data"
    private static let dateKey  = "echoknot.dailyQuote.date"
    private static let langKey  = "echoknot.dailyQuote.language"

    static func cachedForToday(language: String) -> DailyQuote? {
        let today = todayString
        guard UserDefaults.standard.string(forKey: dateKey) == today,
              UserDefaults.standard.string(forKey: langKey) == language,
              let data = UserDefaults.standard.data(forKey: quoteKey),
              let q = try? JSONDecoder().decode(DailyQuote.self, from: data)
        else { return nil }
        return q
    }

    func saveAsToday(language: String) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.quoteKey)
        UserDefaults.standard.set(Self.todayString, forKey: Self.dateKey)
        UserDefaults.standard.set(language, forKey: Self.langKey)
    }

    private static var todayString: String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt.string(from: Date())
    }
}
