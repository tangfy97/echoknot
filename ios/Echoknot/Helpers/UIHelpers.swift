import Foundation
import SwiftUI

enum UIHelpers {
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

    static func learnerTranslationLanguagePromptLabel(for locale: AppLocale) -> String {
        switch locale {
        case .en:
            return "English"
        case .zhCN:
            return "Simplified Chinese (简体中文)"
        case .zhTW:
            return "Traditional Chinese (繁體中文)"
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
                    + Text("knot").fontWeight(.bold).foregroundStyle(AppTheme.orange)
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
