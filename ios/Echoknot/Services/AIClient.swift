import Foundation

struct AIClient: Sendable {
    let expandWord: @Sendable (_ word: String, _ language: String) async throws -> WordEntry.AIExpansion
    let isQuotaExceededError: @Sendable (_ error: Error) -> Bool

    static let live = AIClient(
        expandWord: { word, language in
            try await AIService.expandWord(word: word, language: language)
        },
        isQuotaExceededError: { error in
            AIService.isQuotaExceededError(error)
        }
    )
}
