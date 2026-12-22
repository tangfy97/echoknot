import Foundation

/// A language the learner studies. Raw values are BCP-47 tags, stored and synced as is.
enum LearningLanguage: String, Codable, CaseIterable, Identifiable, Sendable {
    case dutch = "nl"
    case spanish = "es"
    case french = "fr"
    case german = "de"
    case japanese = "ja"
    case korean = "ko"
    case italian = "it"
    case portuguese = "pt"
    case chinese = "zh-Hans"
    case norwegian = "nb"
    case swedish = "sv"
    case english = "en"

    var id: String { rawValue }

    /// The name Echoknot API v1 expects.
    var apiName: String {
        switch self {
        case .dutch: "Dutch"
        case .spanish: "Spanish"
        case .french: "French"
        case .german: "German"
        case .japanese: "Japanese"
        case .korean: "Korean"
        case .italian: "Italian"
        case .portuguese: "Portuguese"
        case .chinese: "Chinese"
        case .norwegian: "Norwegian"
        case .swedish: "Swedish"
        case .english: "English"
        }
    }

    /// The language's name in itself: "Nederlands", "日本語".
    var nativeName: String {
        let locale = Locale(identifier: rawValue)
        let name = locale.localizedString(forIdentifier: rawValue) ?? apiName
        return name.prefix(1).uppercased(with: locale) + name.dropFirst()
    }

    /// 1.x stored English names ("Dutch").
    init?(legacyName: String) {
        guard let match = Self.allCases.first(where: { $0.apiName == legacyName }) else { return nil }
        self = match
    }

    /// The language's name in the reader's language, e.g. "Nederlands" → "Dutch" / "荷兰语".
    var displayName: String {
        Locale.current.localizedString(forIdentifier: rawValue) ?? apiName
    }

    /// An everyday word, shown as the placeholder where a new word is typed.
    var sampleWord: String {
        switch self {
        case .dutch: "fiets"
        case .spanish: "ventana"
        case .french: "fenêtre"
        case .german: "Fenster"
        case .japanese: "窓"
        case .korean: "창문"
        case .italian: "finestra"
        case .portuguese: "janela"
        case .chinese: "窗户"
        case .norwegian: "vindu"
        case .swedish: "fönster"
        case .english: "window"
        }
    }

    /// Languages that write a noun's article before it (de fiets, der Tisch).
    var showsArticle: Bool {
        [.dutch, .german, .french, .spanish, .italian, .portuguese].contains(self)
    }

    /// Written in Latin letters. Answers in these get a Latin keyboard: on a Chinese or
    /// Japanese keyboard, Return would commit the composing letters instead of submitting.
    var usesLatinScript: Bool {
        ![.japanese, .korean, .chinese].contains(self)
    }

    /// The learning languages to offer: everything except the reader's own language.
    static func choices(for learner: LearnerLocale = .current) -> [LearningLanguage] {
        switch learner {
        case .english: allCases.filter { $0 != .english }
        case .simplifiedChinese, .traditionalChinese: allCases.filter { $0 != .chinese }
        }
    }

    /// The languages to offer where `current` is chosen now, so a menu always holds its own value.
    static func choices(including current: LearningLanguage) -> [LearningLanguage] {
        let offered = choices()
        return allCases.filter { offered.contains($0) || $0 == current }
    }
}

/// The language explanations and translations are written in. Follows the app's language.
enum LearnerLocale: String, Codable, Sendable {
    case english = "en"
    case simplifiedChinese = "zh-CN"
    case traditionalChinese = "zh-TW"

    /// API v1 learner locale code.
    var apiCode: String { rawValue }

    static var current: LearnerLocale {
        let preferred = Bundle.main.preferredLocalizations.first ?? "en"
        if preferred.hasPrefix("zh-Hant") || preferred == "zh-TW" || preferred == "zh-HK" { return .traditionalChinese }
        if preferred.hasPrefix("zh") { return .simplifiedChinese }
        return .english
    }
}

/// AI-written details beyond a knot's main fields.
struct KnotDetails: Codable, Equatable, Sendable {
    var exampleClauses: [String] = []
    var etymology: String?
    var synonyms: [String] = []

    var isEmpty: Bool {
        exampleClauses.isEmpty && (etymology?.isEmpty ?? true) && synonyms.isEmpty
    }
}

/// A word tied to the moment the learner met it.
struct Knot: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var word: String
    var language: LearningLanguage
    /// Empty until the learner or AI fills it.
    var translation: String
    var example: String?
    var exampleTranslation: String?
    /// Where the learner met the word.
    var context: String?
    var tags: [String]
    var grammar: WordGrammarInfo?
    var details: KnotDetails?
    var createdAt: Date
    var updatedAt: Date
    /// Set when deleted, so the deletion syncs. Deleted knots are hidden everywhere.
    var deletedAt: Date?

    init(
        id: String = UUID().uuidString,
        word: String,
        language: LearningLanguage,
        translation: String = "",
        example: String? = nil,
        exampleTranslation: String? = nil,
        context: String? = nil,
        tags: [String] = [],
        grammar: WordGrammarInfo? = nil,
        details: KnotDetails? = nil,
        createdAt: Date = .now,
        updatedAt: Date? = nil,
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.word = word
        self.language = language
        self.translation = translation
        self.example = example
        self.exampleTranslation = exampleTranslation
        self.context = context
        self.tags = tags
        self.grammar = grammar
        self.details = details
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
        self.deletedAt = deletedAt
    }

    var isDeleted: Bool { deletedAt != nil }
    var needsMeaning: Bool { translation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var partOfSpeech: WordPartOfSpeech? { grammar?.partOfSpeech }

    /// "de fiets" for Dutch nouns with a known article, otherwise the word.
    var displayWord: String {
        guard language.showsArticle, grammar?.partOfSpeech == .noun,
              let article = grammar?.article.trimmingCharacters(in: .whitespacesAndNewlines),
              !article.isEmpty else { return word }
        return article.hasSuffix("'") ? "\(article)\(word)" : "\(article) \(word)"
    }

    /// Whether AI has written the full entry: grammar forms or notes, phrases, similar words or origin.
    var hasFullEntry: Bool {
        (grammar?.hasDetail ?? false) || !(details?.isEmpty ?? true)
    }

    /// Fills the knot from AI. Without `overwrite`, fields already written stay. With
    /// `adoptLemma`, the word itself becomes AI's dictionary form ("AUtO" → "auto").
    mutating func apply(_ result: EnrichResult, overwrite: Bool, adoptLemma: Bool = false) {
        if adoptLemma, let lemma = result.lemma?.trimmingCharacters(in: .whitespacesAndNewlines), !lemma.isEmpty {
            word = lemma
        }
        func pick(_ current: String?, _ new: String) -> String? {
            let trimmed = new.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return current }
            if overwrite { return trimmed }
            let existing = current?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return existing.isEmpty ? trimmed : current
        }
        translation = pick(translation, result.translation) ?? ""
        example = pick(example, result.sampleUsage)
        exampleTranslation = pick(exampleTranslation, result.sampleUsageTranslation)
        if let newGrammar = result.grammar?.normalized(for: language) {
            if overwrite || grammar == nil {
                grammar = newGrammar
            } else if let current = grammar {
                grammar = current.filledIn(from: newGrammar)
            }
        }
        let newDetails = KnotDetails(
            exampleClauses: result.exampleClauses,
            etymology: result.etymology.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
            synonyms: result.synonyms
        )
        if !newDetails.isEmpty, overwrite || details?.isEmpty ?? true {
            details = newDetails
        }
    }
}

/// A short story written from a few knots.
struct Echo: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var language: LearningLanguage
    var story: String
    var translation: String
    var knotIDs: [String]
    var words: [String]
    var isFavorite: Bool
    var createdAt: Date
    var updatedAt: Date
    var deletedAt: Date?

    init(
        id: String = UUID().uuidString,
        language: LearningLanguage,
        story: String,
        translation: String,
        knotIDs: [String],
        words: [String],
        isFavorite: Bool = false,
        createdAt: Date = .now,
        updatedAt: Date? = nil,
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.language = language
        self.story = story
        self.translation = translation
        self.knotIDs = knotIDs
        self.words = words
        self.isFavorite = isFavorite
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
        self.deletedAt = deletedAt
    }

    var isDeleted: Bool { deletedAt != nil }
}

enum AIConsent: String, Codable, Sendable {
    case undecided
    case granted
    case declined
}

/// Settings that follow the learner across devices.
struct Preferences: Codable, Equatable, Sendable {
    var learningLanguage: LearningLanguage = .dutch
    var level: ProficiencyLevel = .beginnerA2
    /// Story length in sentences, 5 to 10.
    var echoSentences: Int = 5
    /// No longer offered or applied: the app follows the system appearance. Kept so older
    /// records and 1.x settings still decode.
    var theme: ThemeMode = .system
    var aiConsent: AIConsent = .undecided
    var onboardingCompleted = false
    var updatedAt: Date = .distantPast

    static let echoSentenceRange = 5...10
}

extension String {
    var nilIfEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

extension WordGrammarInfo {
    func normalized(for language: LearningLanguage) -> WordGrammarInfo? {
        normalized(for: language.apiName)
    }
}

/// Daily AI limits, shown before the server has answered. The server enforces them
/// (tang-spark.no netlify/echoknot/quota.mjs); keep the two in step.
enum AILimits {
    static let freeFills = 30
    static let premiumFills = 200
    static let freeStories = 10
    static let premiumStories = 30
    static let freeFullEntries = 5
    static let premiumFullEntries = 200
    /// Premium only.
    static let premiumPractice = 30
    static let premiumChecks = 100
}
