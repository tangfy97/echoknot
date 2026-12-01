import Foundation
import SwiftUI

enum UIHelpers {
    static let dictionaryAlphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ").map(String.init)
    static let allLearningLanguageOptions: [String] = [
        "Dutch", "Spanish", "French", "German", "Japanese",
        "Korean", "Italian", "Portuguese", "Chinese", "Norwegian", "Swedish", "English"
    ]

    private static let learningLanguageLabels: [String: (en: String, zhCN: String, zhTW: String)] = [
        "Dutch": ("Dutch", "荷兰语", "荷蘭語"),
        "Spanish": ("Spanish", "西班牙语", "西班牙語"),
        "French": ("French", "法语", "法語"),
        "German": ("German", "德语", "德語"),
        "Japanese": ("Japanese", "日语", "日語"),
        "Korean": ("Korean", "韩语", "韓語"),
        "Italian": ("Italian", "意大利语", "義大利語"),
        "Portuguese": ("Portuguese", "葡萄牙语", "葡萄牙語"),
        "Chinese": ("Chinese (Simplified, Mainland China)", "中文（简体，中国大陆）", "中文（簡體，中國大陸）"),
        "Norwegian": ("Norwegian", "挪威语", "挪威語"),
        "Swedish": ("Swedish", "瑞典语", "瑞典語"),
        "English": ("English", "英语", "英語")
    ]
    private static let learningLanguageFlags: [String: String] = [
        "Dutch": "🇳🇱",
        "Spanish": "🇪🇸",
        "French": "🇫🇷",
        "German": "🇩🇪",
        "Japanese": "🇯🇵",
        "Korean": "🇰🇷",
        "Italian": "🇮🇹",
        "Portuguese": "🇵🇹",
        "Chinese": "🇨🇳",
        "Norwegian": "🇳🇴",
        "Swedish": "🇸🇪",
        "English": "🇬🇧"
    ]
    private static let formatterLock = NSLock()
    private static var dateFormatters: [AppLocale: DateFormatter] = [:]
    private static var timeFormatters: [AppLocale: DateFormatter] = [:]
    private static let inflectedRegexCache = NSCache<NSString, NSRegularExpression>()
    private static let koseligRegex = try? NSRegularExpression(pattern: "(?i)koselig")
    private static let storySplitRegex = try? NSRegularExpression(
        pattern: "(?im)^\\s*#{0,6}\\s*(?:English|Translation|翻译|翻譯|简体中文翻译|繁體中文翻譯)\\s*:?\\s*\\n?",
        options: [.caseInsensitive]
    )
    private static let nounArticlePrefixLanguages: Set<String> = [
        "Dutch", "French", "German", "Italian", "Spanish", "Portuguese", "Norwegian", "Swedish"
    ]
    // Reflexive pronouns that appear as a leading word in verb entries (e.g. "zich verheugen", "sich freuen", "se lever").
    // Stripped only for sort/section keys so the word files under its root letter, not the pronoun's letter.
    private static let reflexivePronounPrefixes: [String: [String]] = [
        "Dutch":     ["zich"],
        "German":    ["sich"],
        "French":    ["se", "s'"],
        "Norwegian": ["seg"],
        "Swedish":   ["sig"],
    ]
    private static let genericInfinitiveLabels = [
        "infinitive", "base form", "dictionary form", "lemma", "plain form"
    ]
    private static let infinitiveLabelsByLanguage: [String: [String]] = [
        "Dutch": ["infinitive"],
        "English": ["base form", "infinitive", "dictionary form"],
        "French": ["infinitive"],
        "German": ["infinitive"],
        "Italian": ["infinitive"],
        "Japanese": ["dictionary form", "plain form"],
        "Korean": ["dictionary form"],
        "Norwegian": ["infinitive"],
        "Portuguese": ["infinitive"],
        "Spanish": ["infinitive"],
        "Swedish": ["infinitive"]
    ]

    static func learningLanguageOptions(for locale: AppLocale, include currentLanguage: String? = nil) -> [String] {
        var options: [String]
        switch locale {
        case .zhCN, .zhTW:
            options = ["English"] + allLearningLanguageOptions.filter { $0 != "English" && $0 != "Chinese" }
        case .en:
            options = allLearningLanguageOptions.filter { $0 != "English" }
        }

        let disallowedCurrentByLocale: String? = {
            switch locale {
            case .en:
                return "English"
            case .zhCN, .zhTW:
                return "Chinese"
            }
        }()

        if let currentLanguage,
           allLearningLanguageOptions.contains(currentLanguage),
           currentLanguage != disallowedCurrentByLocale,
           !options.contains(currentLanguage) {
            options.insert(currentLanguage, at: 0)
        }

        return options
    }

    static func isSupportedLearningLanguage(_ language: String) -> Bool {
        allLearningLanguageOptions.contains(language)
    }

    static func learnerTranslationLanguageLabel(for locale: AppLocale) -> String {
        switch locale {
        case .en:
            return "English"
        case .zhCN:
            return "简体中文"
        case .zhTW:
            return "繁體中文"
        }
    }

    /// What to tell the user when an AI request fails.
    static func aiErrorMessage(_ error: Error, locale: AppLocale) -> String {
        switch error as? AIRequestError {
        case .quotaExceeded:
            return I18n.t(locale, "ai_error_quota")
        case .busy:
            return I18n.t(locale, "ai_error_busy")
        case .offline:
            return I18n.t(locale, "ai_error_offline")
        case .unauthorized:
            return I18n.t(locale, "ai_error_unauthorized")
        case let .invalidInput(message):
            return message
        case .unavailable, .none:
            return I18n.t(locale, "ai_error_unavailable")
        }
    }

    static func formatDate(_ timestamp: Int64, locale: AppLocale) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000)
        let formatter = cachedFormatter(for: locale, includeTime: false)
        formatterLock.lock()
        defer { formatterLock.unlock() }
        return formatter.string(from: date)
    }

    static func formatTime(_ timestamp: Int64, locale: AppLocale) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000)
        let formatter = cachedFormatter(for: locale, includeTime: true)
        formatterLock.lock()
        defer { formatterLock.unlock() }
        return formatter.string(from: date)
    }

    static func getAnchor(_ entry: WordEntry) -> String {
        guard let context = entry.context?.trimmingCharacters(in: .whitespacesAndNewlines), !context.isEmpty else {
            return "No anchor"
        }
        let head = context.split(whereSeparator: { $0 == "," || $0 == "." }).first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return head.isEmpty ? "No anchor" : head
    }

    static func learningLanguageLabel(_ language: String, locale: AppLocale) -> String {
        guard let label = learningLanguageLabels[language] else { return language }
        switch locale {
        case .en: return label.en
        case .zhCN: return label.zhCN
        case .zhTW: return label.zhTW
        }
    }

    static func learningLanguageFlag(_ language: String) -> String {
        learningLanguageFlags[language] ?? "🌍"
    }

    static func dictionarySectionTitle(for word: String) -> String {
        let folded = word
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .uppercased()

        guard let first = folded.first, first.isLetter else {
            return "#"
        }

        return String(first)
    }

    static func dictionarySortKey(_ entry: WordEntry) -> String {
        let lemma = preferredLemma(for: entry)
        guard let prefixes = reflexivePronounPrefixes[entry.language] else { return lemma }
        for prefix in prefixes {
            let candidate = prefix + " "
            if lemma.lowercased().hasPrefix(candidate.lowercased()) {
                return String(lemma.dropFirst(candidate.count))
            }
        }
        return lemma
    }

    static func displayWord(_ entry: WordEntry) -> String {
        let lemma = preferredLemma(for: entry)
        guard let grammar = entry.effectiveGrammar,
              grammar.partOfSpeech == .noun else {
            return lemma
        }

        let article = grammar.article.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !article.isEmpty else { return lemma }

        let prefixedCandidate = "\(article) \(lemma)"
        if nounArticlePrefixLanguages.contains(entry.language) {
            return prefixedCandidate
        }

        if entry.language == "English" {
            return lemma
        }

        return "\(lemma) (\(article))"
    }

    static func wordPartOfSpeechLabel(_ partOfSpeech: WordPartOfSpeech, locale: AppLocale) -> String {
        switch partOfSpeech {
        case .noun:
            return I18n.t(locale, "grammar_type_noun")
        case .verb:
            return I18n.t(locale, "grammar_type_verb")
        case .adjective:
            return I18n.t(locale, "grammar_type_adjective")
        case .adverb:
            return I18n.t(locale, "grammar_type_adverb")
        case .pronoun:
            return I18n.t(locale, "grammar_type_pronoun")
        case .preposition:
            return I18n.t(locale, "grammar_type_preposition")
        case .conjunction:
            return I18n.t(locale, "grammar_type_conjunction")
        case .determiner:
            return I18n.t(locale, "grammar_type_determiner")
        case .interjection:
            return I18n.t(locale, "grammar_type_interjection")
        case .numeral:
            return I18n.t(locale, "grammar_type_numeral")
        case .particle:
            return I18n.t(locale, "grammar_type_particle")
        case .phrase:
            return I18n.t(locale, "grammar_type_phrase")
        case .other:
            return I18n.t(locale, "grammar_type_other")
        }
    }

    static func wordGrammarSummary(_ entry: WordEntry, locale: AppLocale) -> String? {
        guard let grammar = entry.effectiveGrammar else { return nil }
        var parts: [String] = []

        if let partOfSpeech = grammar.partOfSpeech {
            parts.append(wordPartOfSpeechLabel(partOfSpeech, locale: locale))
        }

        switch grammar.partOfSpeech {
        case .noun:
            let plural = grammar.pluralForm.trimmingCharacters(in: .whitespacesAndNewlines)
            if !plural.isEmpty {
                parts.append("\(grammarFieldLabel(.plural, locale: locale)) \(plural)")
            }
        case .verb:
            if let signature = preferredVerbSignature(entry, grammar: grammar, locale: locale) {
                parts.append(signature)
            }
        default:
            break
        }

        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    static func dictionaryRowSummary(_ entry: WordEntry, locale: AppLocale) -> String? {
        guard let partOfSpeech = entry.effectiveGrammar?.partOfSpeech else { return nil }
        return wordPartOfSpeechLabel(partOfSpeech, locale: locale)
    }

    static func dictionaryDisplayTranslation(_ entry: WordEntry) -> String {
        lowercasedLeadingCharacter(entry.translation)
    }

    /// The word to display in a row that already shows the article separately.
    /// Returns the lemma (infinitive for verbs) without any article or reflexive prefix so
    /// the display never doubles up even before normalization is run.
    static func bareWordDisplay(_ entry: WordEntry) -> String {
        let lemma = preferredLemma(for: entry)
        // Strip article prefix for nouns
        if let article = entry.effectiveGrammar?.article.trimmingCharacters(in: .whitespacesAndNewlines),
           !article.isEmpty {
            let prefix = article + " "
            if lemma.lowercased().hasPrefix(prefix.lowercased()) {
                return String(lemma.dropFirst(prefix.count))
            }
            return lemma
        }
        // Strip reflexive pronoun prefix for verbs
        if let pronoun = reflexivePronoun(entry) {
            let prefix = pronoun + " "
            if lemma.lowercased().hasPrefix(prefix.lowercased()) {
                return String(lemma.dropFirst(prefix.count))
            }
        }
        return lemma
    }

    /// Returns the reflexive pronoun (e.g. "zich", "sich", "se") if the verb entry starts with one, otherwise nil.
    static func reflexivePronoun(_ entry: WordEntry) -> String? {
        let lemma = preferredLemma(for: entry)
        guard let grammar = entry.effectiveGrammar,
              grammar.partOfSpeech == .verb,
              let prefixes = reflexivePronounPrefixes[entry.language] else { return nil }
        for prefix in prefixes {
            if lemma.lowercased().hasPrefix((prefix + " ").lowercased()) {
                return prefix
            }
        }
        return nil
    }

    /// Returns the grammatical article for noun entries in languages that use them, otherwise nil.
    static func nounArticlePrefix(_ entry: WordEntry) -> String? {
        guard let grammar = entry.effectiveGrammar,
              grammar.partOfSpeech == .noun else { return nil }
        let article = grammar.article.trimmingCharacters(in: .whitespacesAndNewlines)
        return article.isEmpty ? nil : article
    }

    private static func preferredLemma(for entry: WordEntry) -> String {
        let rawWord = entry.word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let grammar = entry.effectiveGrammar,
              grammar.partOfSpeech == .verb else {
            return rawWord
        }

        guard let infinitive = preferredVerbLemma(entry, grammar: grammar) else {
            return rawWord
        }

        if rawWord.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            == infinitive.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current) {
            return rawWord
        }

        return infinitive
    }

    private static func preferredVerbLemma(_ entry: WordEntry, grammar: WordGrammarInfo) -> String? {
        let labels = infinitiveLabelsByLanguage[entry.language] ?? genericInfinitiveLabels
        if let value = grammarValue(in: grammar, matchingAny: labels) {
            return value
        }

        let rawWord = entry.word.trimmingCharacters(in: .whitespacesAndNewlines)
        return rawWord.isEmpty ? nil : rawWord
    }

    private static func preferredVerbSignature(_ entry: WordEntry, grammar: WordGrammarInfo, locale: AppLocale) -> String? {
        let past = grammar.pastForm.trimmingCharacters(in: .whitespacesAndNewlines)
        let participle = grammar.pastParticiple.trimmingCharacters(in: .whitespacesAndNewlines)

        switch entry.language {
        case "French", "Italian", "Portuguese", "Spanish":
            if !participle.isEmpty {
                return "\(grammarFieldLabel(.pastParticiple, locale: locale)) \(participle)"
            }
            if !past.isEmpty {
                return "\(grammarFieldLabel(.past, locale: locale)) \(past)"
            }
        default:
            if !past.isEmpty {
                return "\(grammarFieldLabel(.past, locale: locale)) \(past)"
            }
            if !participle.isEmpty {
                return "\(grammarFieldLabel(.pastParticiple, locale: locale)) \(participle)"
            }
        }

        return nil
    }

    private static func grammarValue(in grammar: WordGrammarInfo, matchingAny labels: [String]) -> String? {
        let normalizedLabels = Set(labels.map(normalizedGrammarLabel))
        for item in grammar.paradigm {
            let normalizedLabel = normalizedGrammarLabel(item.label)
            if normalizedLabels.contains(normalizedLabel) {
                let value = item.value.trimmingCharacters(in: .whitespacesAndNewlines)
                if !value.isEmpty {
                    return value
                }
            }
        }
        return nil
    }

    private static func normalizedGrammarLabel(_ label: String) -> String {
        label
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .lowercased()
            .replacingOccurrences(of: "[^a-z0-9]+", with: "", options: .regularExpression)
    }

    private static func lowercasedLeadingCharacter(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return value }
        return first.lowercased() + trimmed.dropFirst()
    }

    static func grammarFields(for partOfSpeech: WordPartOfSpeech?, language: String) -> [WordGrammarField] {
        switch partOfSpeech {
        case .noun:
            if language == "Dutch" {
                return [.plural, .diminutive]
            }
            return [.plural]
        case .verb:
            return [.present, .past, .pastParticiple]
        case .adjective:
            return [.comparative, .superlative]
        case .adverb, .pronoun, .preposition, .conjunction, .determiner, .interjection, .numeral, .particle, .phrase, .other, .none:
            return []
        }
    }

    static func grammarFieldLabel(_ field: WordGrammarField, locale: AppLocale) -> String {
        switch field {
        case .plural:
            return I18n.t(locale, "grammar_form_plural")
        case .diminutive:
            return I18n.t(locale, "grammar_form_diminutive")
        case .present:
            return I18n.t(locale, "grammar_form_present")
        case .past:
            return I18n.t(locale, "grammar_form_past")
        case .pastParticiple:
            return I18n.t(locale, "grammar_form_past_participle")
        case .comparative:
            return I18n.t(locale, "grammar_form_comparative")
        case .superlative:
            return I18n.t(locale, "grammar_form_superlative")
        }
    }

    static func grammarArticleOptions(for language: String, partOfSpeech: WordPartOfSpeech?) -> [String] {
        guard partOfSpeech == .noun else { return [] }
        switch language {
        case "Dutch":
            return ["de", "het"]
        case "German":
            return ["der", "die", "das"]
        case "French":
            return ["le", "la", "les", "l'"]
        case "Spanish":
            return ["el", "la", "los", "las"]
        case "Italian":
            return ["il", "lo", "la", "i", "gli", "le"]
        case "Portuguese":
            return ["o", "a", "os", "as"]
        case "Norwegian":
            return ["en", "ei", "et"]
        case "Swedish":
            return ["en", "ett"]
        default:
            return []
        }
    }

    static func matchesFirstLetterQuery(_ query: String, fields: [String]) -> Bool {
        let normalizedQuery = normalizedFirstLetterQuery(query)
        return matchesFirstLetterQuery(normalizedQuery: normalizedQuery, fields: fields)
    }

    static func matchesFirstLetterQuery(normalizedQuery: String, fields: [String]) -> Bool {
        guard !normalizedQuery.isEmpty else { return true }

        for field in fields where fieldHasPrefixMatch(field, normalizedQuery: normalizedQuery) {
            return true
        }

        return false
    }

    static func normalizedFirstLetterQuery(_ query: String) -> String {
        normalizedSearchTerm(query)
    }

    static func contextHints(for locale: AppLocale) -> [String] {
        switch locale {
        case .zhCN:
            return ["在地铁通勤时", "在咖啡店排队时", "在工作会议中", "在 YouTube 视频里", "在播客里", "和朋友聊天时"]
        case .zhTW:
            return ["在捷運通勤時", "在咖啡店排隊時", "在工作會議中", "在 YouTube 影片裡", "在 Podcast 裡", "和朋友聊天時"]
        case .en:
            return ["On the train commute", "In a cafe queue", "During a work meeting", "From a YouTube video", "From a podcast episode", "While texting a friend"]
        }
    }

    static func renderBrandAwareText(_ text: String) -> Text {
        let chunks = text.components(separatedBy: "Echoknot")
        var result = Text("")
        for idx in chunks.indices {
            result = result + renderKoseligAwareText(chunks[idx])
            if idx != chunks.count - 1 {
                result = result
                    + Text("Echo").fontWeight(.bold)
                    + Text("knot").fontWeight(.bold).foregroundStyle(AppTheme.orangeStrong)
            }
        }
        return result
    }

    private static func renderKoseligAwareText(_ text: String) -> Text {
        guard let regex = koseligRegex else {
            return Text(text)
        }

        let nsRange = NSRange(text.startIndex..., in: text)
        let matches = regex.matches(in: text, options: [], range: nsRange)
        guard !matches.isEmpty else { return Text(text) }

        var rendered = Text("")
        var cursor = text.startIndex

        for match in matches {
            guard let range = Range(match.range, in: text) else { continue }

            if cursor < range.lowerBound {
                rendered = rendered + Text(String(text[cursor..<range.lowerBound]))
            }

            rendered = rendered + Text(String(text[range])).italic()
            cursor = range.upperBound
        }

        if cursor < text.endIndex {
            rendered = rendered + Text(String(text[cursor...]))
        }

        return rendered
    }

    static func splitEchoStory(_ story: String) -> (source: String, english: String) {
        guard let regex = storySplitRegex else {
            return (story.trimmingCharacters(in: .whitespacesAndNewlines), "")
        }

        let fullRange = NSRange(story.startIndex..., in: story)
        guard let match = regex.firstMatch(in: story, options: [], range: fullRange),
              let matchRange = Range(match.range, in: story) else {
            return (story.trimmingCharacters(in: .whitespacesAndNewlines), "")
        }

        let source = String(story[..<matchRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        let english = String(story[matchRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        return (source, english)
    }

    static func normalizedMarkdownLine(_ line: String) -> String {
        var result = line.replacingOccurrences(of: "^#{1,6}\\s*", with: "", options: .regularExpression)
        result = result.replacingOccurrences(of: "\\*\\*(.*?)\\*\\*", with: "$1", options: .regularExpression)
        result = result.replacingOccurrences(of: "__(.*?)__", with: "$1", options: .regularExpression)
        result = result.replacingOccurrences(of: "`([^`]+)`", with: "$1", options: .regularExpression)
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func terminologyTerms(for locale: AppLocale) -> [String] {
        switch locale {
        case .en:
            return ["Echo chamber", "knot", "knots", "memory anchor", "anchor"]
        case .zhCN:
            return ["回声舱", "词结", "记忆场景"]
        case .zhTW:
            return ["回聲艙", "詞結", "記憶情境"]
        }
    }

    static func highlightedTerminology(_ text: String, locale: AppLocale) -> AttributedString {
        highlightedString(text, terms: terminologyTerms(for: locale))
    }

    static func highlightedSampleSentence(_ sentence: String, knot: String) -> AttributedString {
        let content = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        var attributed = AttributedString(content)
        attributed.font = .system(size: 15, weight: .regular, design: .rounded).italic()
        attributed.foregroundColor = AppTheme.textSecondary

        let term = knot.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return attributed }

        guard let regex = inflectedRegex(for: term) else {
            return attributed
        }

        let nsRange = NSRange(content.startIndex..., in: content)
        regex.matches(in: content, options: [], range: nsRange).forEach { match in
            guard let swiftRange = Range(match.range, in: content),
                  let lower = AttributedString.Index(swiftRange.lowerBound, within: attributed),
                  let upper = AttributedString.Index(swiftRange.upperBound, within: attributed) else {
                return
            }
            attributed[lower..<upper].backgroundColor = AppTheme.storyHighlightBackground
            attributed[lower..<upper].foregroundColor = AppTheme.storyHighlightForeground
            attributed[lower..<upper].font = .system(size: 15, weight: .semibold, design: .rounded).italic()
        }

        return attributed
    }

    static func highlightedString(_ text: String, terms: [String], useHighlightFont: Bool = true) -> AttributedString {
        highlightedString(text, normalizedTerms: normalizedHighlightTerms(terms), useHighlightFont: useHighlightFont)
    }

    static func highlightedString(_ text: String, normalizedTerms: [String], useHighlightFont: Bool = true) -> AttributedString {
        var attributed = AttributedString(text)
        for term in normalizedTerms {
            guard let regex = inflectedRegex(for: term) else { continue }
            let nsRange = NSRange(text.startIndex..., in: text)

            regex.matches(in: text, options: [], range: nsRange).forEach { match in
                guard let swiftRange = Range(match.range, in: text),
                      let lower = AttributedString.Index(swiftRange.lowerBound, within: attributed),
                      let upper = AttributedString.Index(swiftRange.upperBound, within: attributed) else {
                    return
                }
                attributed[lower..<upper].backgroundColor = AppTheme.storyHighlightBackground
                attributed[lower..<upper].foregroundColor = AppTheme.storyHighlightForeground
                if useHighlightFont {
                    attributed[lower..<upper].font = .system(size: 15, weight: .semibold, design: .rounded)
                }
            }
        }

        return attributed
    }

    static func normalizedHighlightTerms(_ terms: [String]) -> [String] {
        Array(Set(terms.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }))
            .sorted { $0.count > $1.count }
    }

    static func containsInflectedMatch(in text: String, term: String) -> Bool {
        guard let regex = inflectedRegex(for: term) else {
            return false
        }
        let nsRange = NSRange(text.startIndex..., in: text)
        return regex.firstMatch(in: text, options: [], range: nsRange) != nil
    }

    private static func inflectedWordPattern(for term: String) -> String {
        let escaped = NSRegularExpression.escapedPattern(for: term)
        // Match full token starting with the knot term, including common inflection suffixes.
        return "(?<![\\p{L}\\p{M}])\(escaped)[\\p{L}\\p{M}'’-]*(?![\\p{L}\\p{M}])"
    }

    private static func inflectedRegex(for term: String) -> NSRegularExpression? {
        let cacheKey = term.lowercased() as NSString
        if let cached = inflectedRegexCache.object(forKey: cacheKey) {
            return cached
        }

        let pattern = inflectedWordPattern(for: term)
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        inflectedRegexCache.setObject(regex, forKey: cacheKey)
        return regex
    }

    private static func normalizedSearchTerm(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .lowercased()
    }

    private static func fieldHasPrefixMatch(_ field: String, normalizedQuery: String) -> Bool {
        let normalizedField = normalizedSearchTerm(field)
        guard !normalizedField.isEmpty else { return false }

        if normalizedField.hasPrefix(normalizedQuery) {
            return true
        }

        let tokens = normalizedField.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        return tokens.contains { $0.hasPrefix(normalizedQuery) }
    }

    private static func cachedFormatter(for locale: AppLocale, includeTime: Bool) -> DateFormatter {
        formatterLock.lock()
        defer { formatterLock.unlock() }

        if includeTime, let cached = timeFormatters[locale] {
            return cached
        }
        if !includeTime, let cached = dateFormatters[locale] {
            return cached
        }

        let formatter = DateFormatter()
        formatter.doesRelativeDateFormatting = false

        if includeTime {
            formatter.locale = Locale(identifier: localeIdentifier(for: locale))
            formatter.dateStyle = .none
            formatter.timeStyle = .short
        } else {
            // Explicit date format regardless of system locale:
            // EN → DD/MM/YYYY (European standard), ZH → YYYY/MM/DD
            formatter.locale = Locale(identifier: "en_US_POSIX")
            switch locale {
            case .en:
                formatter.dateFormat = "dd/MM/yyyy"
            case .zhCN, .zhTW:
                formatter.dateFormat = "yyyy/MM/dd"
            }
        }

        if includeTime {
            timeFormatters[locale] = formatter
        } else {
            dateFormatters[locale] = formatter
        }
        return formatter
    }

    private static func localeIdentifier(for locale: AppLocale) -> String {
        switch locale {
        case .en:
            return "en_US"
        case .zhCN:
            return "zh_Hans_CN"
        case .zhTW:
            return "zh_Hant_TW"
        }
    }
}
