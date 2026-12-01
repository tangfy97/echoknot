import Foundation

enum WordPartOfSpeech: String, Codable, CaseIterable, Sendable {
    case noun
    case verb
    case adjective
    case adverb
    case pronoun
    case preposition
    case conjunction
    case determiner
    case interjection
    case numeral
    case particle
    case phrase
    case other

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = (try? container.decode(String.self)) ?? ""
        let normalized = rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: " ", with: "")

        switch normalized {
        case "noun", "n", "substantive", "propernoun", "commonnoun", "countablenoun", "uncountablenoun", "massnoun", "gerund":
            self = .noun
        case "verb", "v", "auxiliary", "auxiliaryverb", "modal", "modalverb", "copula":
            self = .verb
        case "adjective", "adj", "participle", "pastparticiple", "presentparticiple":
            self = .adjective
        case "adverb", "adv":
            self = .adverb
        case "pronoun", "pron":
            self = .pronoun
        case "preposition", "prep", "adposition", "postposition":
            self = .preposition
        case "conjunction", "conj", "coordinatingconjunction", "subordinatingconjunction":
            self = .conjunction
        case "determiner", "det", "article", "art":
            self = .determiner
        case "interjection", "interj":
            self = .interjection
        case "numeral", "number", "cardinal", "ordinal":
            self = .numeral
        case "particle", "part":
            self = .particle
        case "phrase", "expression", "idiom", "collocation", "chunk", "nounphrase", "verbphrase", "adjectivephrase", "adverbphrase", "prepositionalphrase", "phrasalverb":
            self = .phrase
        default:
            self = .other
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

enum WordGrammarField: String, CaseIterable, Codable, Sendable {
    case plural
    case diminutive
    case present
    case past
    case pastParticiple
    case comparative
    case superlative
}

struct WordInfoField: Codable, Equatable, Sendable, Identifiable {
    var label: String
    var value: String

    var id: String {
        "\(label.lowercased())|\(value.lowercased())"
    }

    init(label: String = "", value: String = "") {
        self.label = label
        self.value = value
    }

    private enum CodingKeys: String, CodingKey {
        case label
        case value
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        label = try container.decodeIfPresent(String.self, forKey: .label) ?? ""
        value = try container.decodeIfPresent(String.self, forKey: .value) ?? ""
    }

    func normalized() -> WordInfoField? {
        let normalizedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedLabel.isEmpty, !normalizedValue.isEmpty else { return nil }
        return WordInfoField(label: normalizedLabel, value: normalizedValue)
    }
}

struct WordGrammarInfo: Codable, Equatable, Sendable {
    var partOfSpeech: WordPartOfSpeech?
    var article: String
    var headlineInfo: String
    var briefHint: String
    var pluralForm: String
    var diminutiveForm: String
    var presentForm: String
    var pastForm: String
    var pastParticiple: String
    var comparativeForm: String
    var superlativeForm: String
    var paradigm: [WordInfoField]
    var notes: [WordInfoField]

    init(
        partOfSpeech: WordPartOfSpeech? = nil,
        article: String = "",
        headlineInfo: String = "",
        briefHint: String = "",
        pluralForm: String = "",
        diminutiveForm: String = "",
        presentForm: String = "",
        pastForm: String = "",
        pastParticiple: String = "",
        comparativeForm: String = "",
        superlativeForm: String = "",
        paradigm: [WordInfoField] = [],
        notes: [WordInfoField] = []
    ) {
        self.partOfSpeech = partOfSpeech
        self.article = article
        self.headlineInfo = headlineInfo
        self.briefHint = briefHint
        self.pluralForm = pluralForm
        self.diminutiveForm = diminutiveForm
        self.presentForm = presentForm
        self.pastForm = pastForm
        self.pastParticiple = pastParticiple
        self.comparativeForm = comparativeForm
        self.superlativeForm = superlativeForm
        self.paradigm = paradigm
        self.notes = notes
    }

    private enum CodingKeys: String, CodingKey {
        case partOfSpeech
        case article
        case headlineInfo
        case briefHint
        case pluralForm
        case diminutiveForm
        case presentForm
        case pastForm
        case pastParticiple
        case comparativeForm
        case superlativeForm
        case paradigm
        case notes
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        partOfSpeech = try container.decodeIfPresent(WordPartOfSpeech.self, forKey: .partOfSpeech)
        article = try container.decodeIfPresent(String.self, forKey: .article) ?? ""
        headlineInfo = try container.decodeIfPresent(String.self, forKey: .headlineInfo) ?? ""
        briefHint = try container.decodeIfPresent(String.self, forKey: .briefHint) ?? ""
        pluralForm = try container.decodeIfPresent(String.self, forKey: .pluralForm) ?? ""
        diminutiveForm = try container.decodeIfPresent(String.self, forKey: .diminutiveForm) ?? ""
        presentForm = try container.decodeIfPresent(String.self, forKey: .presentForm) ?? ""
        pastForm = try container.decodeIfPresent(String.self, forKey: .pastForm) ?? ""
        pastParticiple = try container.decodeIfPresent(String.self, forKey: .pastParticiple) ?? ""
        comparativeForm = try container.decodeIfPresent(String.self, forKey: .comparativeForm) ?? ""
        superlativeForm = try container.decodeIfPresent(String.self, forKey: .superlativeForm) ?? ""
        paradigm = try container.decodeIfPresent([WordInfoField].self, forKey: .paradigm) ?? []
        notes = try container.decodeIfPresent([WordInfoField].self, forKey: .notes) ?? []
    }

    var hasContent: Bool {
        partOfSpeech != nil
            || !article.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !headlineInfo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !briefHint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !pluralForm.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !diminutiveForm.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !presentForm.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !pastForm.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !pastParticiple.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !comparativeForm.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !superlativeForm.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !paradigm.isEmpty
            || !notes.isEmpty
    }

    func value(for field: WordGrammarField) -> String {
        switch field {
        case .plural:
            return pluralForm
        case .diminutive:
            return diminutiveForm
        case .present:
            return presentForm
        case .past:
            return pastForm
        case .pastParticiple:
            return pastParticiple
        case .comparative:
            return comparativeForm
        case .superlative:
            return superlativeForm
        }
    }

    mutating func setValue(_ value: String, for field: WordGrammarField) {
        switch field {
        case .plural:
            pluralForm = value
        case .diminutive:
            diminutiveForm = value
        case .present:
            presentForm = value
        case .past:
            pastForm = value
        case .pastParticiple:
            pastParticiple = value
        case .comparative:
            comparativeForm = value
        case .superlative:
            superlativeForm = value
        }
    }

    func normalized(for language: String) -> WordGrammarInfo? {
        var normalized = self
        normalized.article = article.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.headlineInfo = headlineInfo.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.briefHint = briefHint.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.pluralForm = pluralForm.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.diminutiveForm = diminutiveForm.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.presentForm = presentForm.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.pastForm = pastForm.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.pastParticiple = pastParticiple.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.comparativeForm = comparativeForm.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.superlativeForm = superlativeForm.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.paradigm = paradigm.compactMap { $0.normalized() }
        normalized.notes = notes.compactMap { $0.normalized() }

        if language == "Dutch", normalized.partOfSpeech == .noun {
            normalized.article = normalized.article.lowercased()
        } else if normalized.partOfSpeech != .noun {
            normalized.article = ""
        }

        return normalized.hasContent ? normalized : nil
    }
}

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
