import Foundation

struct AIClient: Sendable {
    let autoFillWord: @Sendable (_ word: String, _ language: String, _ locale: AppLocale, _ proficiencyLevel: AppProficiencyLevel) async throws -> AutoFillResult
    let refreshWordDetails: @Sendable (_ word: String, _ language: String, _ locale: AppLocale, _ proficiencyLevel: AppProficiencyLevel) async throws -> WordRefreshResult
    let isQuotaExceededError: @Sendable (_ error: Error) -> Bool

    static let live = AIClient(
        autoFillWord: { word, language, locale, proficiencyLevel in
            try await AIService.autoFillWord(
                word: word,
                targetLanguage: language,
                learnerLocale: locale,
                proficiencyLevel: proficiencyLevel
            )
        },
        refreshWordDetails: { word, language, locale, proficiencyLevel in
            try await AIService.refreshWordDetails(
                word: word,
                language: language,
                learnerLocale: locale,
                proficiencyLevel: proficiencyLevel
            )
        },
        isQuotaExceededError: { error in
            AIService.isQuotaExceededError(error)
        }
    )
}
