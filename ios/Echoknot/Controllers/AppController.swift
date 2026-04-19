import Foundation
import Observation
import SwiftUI
import UIKit

@MainActor
@Observable
final class AppController {
    enum AppControllerError: LocalizedError {
        case syncTimeout
        var errorDescription: String? {
            "Sync timed out. Check your connection and try again."
        }
    }

    enum Screen: String {
        case dashboard
        case dictionary
        case add
        case echo
        case settings
        case echoLab
    }

    enum ExportFormat: String, CaseIterable, Identifiable {
        case json
        case pdf

        var id: String { rawValue }
    }

    var vocab: [WordEntry] = []
    var settings: AppSettings = .default
    var recentEchos: [EchoStory] = []
    var favoriteEchos: [EchoStory] = []
    var echoLabRuns: [EchoLabRun] = []
    var echoLabLibrary: [EchoLabLibraryItem] = []
    var showWalkthrough = false
    var currentScreen: Screen = .dashboard
    var accountSession: AppAccountSession = .signedOut
    var cloudSyncState: CloudSyncState = .localOnly
    var isAccountActionInFlight = false
    var premiumAccessState: PremiumAccessState = .checking
    var isPremiumActionInFlight = false

    @ObservationIgnored
    private let stateStore: any AppStateStore
    @ObservationIgnored
    private let aiClient: AIClient
    @ObservationIgnored
    private let authService: any AppAuthServing
    @ObservationIgnored
    private let cloudSyncService: any AppCloudSyncing
    @ObservationIgnored
    private let premiumService: any PremiumEntitlementServing
    @ObservationIgnored
    private var initialized = false
    @ObservationIgnored
    private var hasHydrated = false
    @ObservationIgnored
    private var hasStartedLoading = false
    @ObservationIgnored
    private var hasStartedObservingAuth = false
    @ObservationIgnored
    private var hasStartedObservingPremium = false
    @ObservationIgnored
    private var didMutateBeforeHydration = false
    @ObservationIgnored
    private var persistSequence: UInt64 = 0
    @ObservationIgnored
    private var pendingCloudUploadTask: Task<Void, Never>?

    var locale: AppLocale {
        I18n.resolveLocale(settings.appLanguage)
    }

    init(
        stateStore: any AppStateStore = AppStorage.shared,
        aiClient: AIClient = .live,
        authService: (any AppAuthServing)? = nil,
        cloudSyncService: (any AppCloudSyncing)? = nil,
        premiumService: (any PremiumEntitlementServing)? = nil,
        initialState: PersistedState? = nil
    ) {
        self.stateStore = stateStore
        self.aiClient = aiClient
        let resolvedAuthService = authService ?? FirebaseAuthService.shared
        let resolvedCloudSyncService = cloudSyncService ?? FirestoreSyncService.shared
        let resolvedPremiumService = premiumService ?? PremiumEntitlementService.shared
        self.authService = resolvedAuthService
        self.cloudSyncService = resolvedCloudSyncService
        self.premiumService = resolvedPremiumService
        self.accountSession = resolvedAuthService.currentSession
        self.premiumAccessState = resolvedPremiumService.currentState
        if let initialState {
            self.vocab = initialState.vocab.sorted { $0.createdAt > $1.createdAt }
            self.settings = initialState.settings
            self.recentEchos = Self.normalizedRecentEchos(initialState.recentEchos)
            self.favoriteEchos = Self.normalizedFavoriteEchos(initialState.favoriteEchos)
            self.echoLabRuns = Self.normalizedEchoLabRuns(initialState.echoLabRuns)
            self.echoLabLibrary = Self.normalizedEchoLabLibrary(initialState.echoLabLibrary)
            self.showWalkthrough = !initialState.settings.onboardingSeen
            self.initialized = true
        }
    }

    func start() {
        guard !hasStartedLoading else { return }
        hasStartedLoading = true
        startAuthObservationIfNeeded()
        startPremiumObservationIfNeeded()
        Task { await loadState() }
    }

    func signInWithApple() {
        guard premiumAccessState.hasPremiumAccess else {
            cloudSyncState = .failed("Premium unlock is required before account sign-in.")
            return
        }
        guard !isAccountActionInFlight else { return }
        isAccountActionInFlight = true
        cloudSyncState = .syncing

        Task {
            do {
                let session = try await authService.signInWithApple()
                await MainActor.run {
                    accountSession = session
                    isAccountActionInFlight = false
                    if initialized {
                        syncNow()
                    }
                }
            } catch {
                await MainActor.run {
                    isAccountActionInFlight = false
                    cloudSyncState = .failed(error.localizedDescription)
                }
            }
        }
    }

    func signOut() {
        guard !isAccountActionInFlight else { return }
        do {
            try authService.signOut()
            cloudSyncState = .localOnly
        } catch {
            cloudSyncState = .failed(error.localizedDescription)
        }
    }

    func syncNow() {
        guard premiumAccessState.hasPremiumAccess else { return }
        guard let profile = accountSession.profile else { return }
        guard !isAccountActionInFlight else { return }
        isAccountActionInFlight = true
        cloudSyncState = .syncing

        Task {
            do {
                let syncedState = try await withThrowingTaskGroup(of: PersistedState.self) { group in
                    group.addTask {
                        try await self.cloudSyncService.synchronize(profile: profile, localState: self.currentSnapshot())
                    }
                    group.addTask {
                        try await Task.sleep(for: .seconds(30))
                        throw AppControllerError.syncTimeout
                    }
                    let result = try await group.next()!
                    group.cancelAll()
                    return result
                }
                await MainActor.run {
                    applyLoadedState(syncedState)
                    isAccountActionInFlight = false
                    persist(skipCloudSync: true)
                    cloudSyncState = .synced
                }
            } catch {
                await MainActor.run {
                    isAccountActionInFlight = false
                    cloudSyncState = .failed(error.localizedDescription)
                }
            }
        }
    }

    func purchasePremium() {
        guard !isPremiumActionInFlight else { return }
        isPremiumActionInFlight = true

        Task {
            do {
                let state = try await premiumService.purchasePremium()
                await MainActor.run {
                    premiumAccessState = state
                    isPremiumActionInFlight = false
                    if state.hasPremiumAccess, initialized, accountSession.isSignedIn {
                        syncNow()
                    }
                }
            } catch PremiumEntitlementError.purchaseCancelled {
                await MainActor.run { isPremiumActionInFlight = false }
            } catch {
                await MainActor.run {
                    premiumAccessState = .error(error.localizedDescription)
                    isPremiumActionInFlight = false
                }
            }
        }
    }

    func restorePremiumPurchases() {
        guard !isPremiumActionInFlight else { return }
        isPremiumActionInFlight = true

        Task {
            do {
                let state = try await premiumService.restorePurchases()
                await MainActor.run {
                    premiumAccessState = state
                    isPremiumActionInFlight = false
                    if state.hasPremiumAccess, initialized, accountSession.isSignedIn {
                        syncNow()
                    }
                }
            } catch PremiumEntitlementError.purchaseCancelled {
                await MainActor.run { isPremiumActionInFlight = false }
            } catch {
                await MainActor.run {
                    premiumAccessState = .error(error.localizedDescription)
                    isPremiumActionInFlight = false
                }
            }
        }
    }

    func redeemPremiumOfferCode() {
        premiumService.presentOfferCodeRedemptionSheet()
    }

    var premiumHasInviteCodePath: Bool { premiumService.hasInviteCodePath }

    @discardableResult
    func redeemPremiumInviteCode(_ code: String) -> Bool {
        let success = premiumService.redeemInviteCode(code)
        if success { premiumAccessState = premiumService.currentState }
        return success
    }

    func setScreen(_ screen: Screen) {
        currentScreen = screen
    }

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        markStateMutation()
        mutate(&settings)
        persist()
    }

    func markAIQuotaExceeded() {
        markStateMutation()
        settings.aiQuotaExceeded = true
        persist()
    }

    // MARK: – Daily AI quota

    private static let cloudSyncDebounceNs: UInt64 = 500_000_000

    private static let dayFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = .current
        return fmt
    }()

    /// Today's date as a "yyyy-MM-dd" string in the device's local timezone.
    private static func todayDateString() -> String {
        dayFormatter.string(from: Date())
    }

    private static func yesterdayDateString() -> String {
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        return dayFormatter.string(from: yesterday)
    }

    private static func currentTimeMs() -> Int64 {
        Int64(Date().timeIntervalSince1970 * 1000)
    }

    private func updateStreakAfterCapture() {
        let today = Self.todayDateString()
        guard settings.lastKnotDateString != today else { return }
        let yesterday = Self.yesterdayDateString()
        if settings.lastKnotDateString == yesterday {
            settings.streakCount += 1
        } else {
            settings.streakCount = 1
        }
        settings.lastKnotDateString = today
    }

    var hasStreakToday: Bool {
        settings.lastKnotDateString == Self.todayDateString()
    }

    /// Resets both daily counters when the stored date differs from today.
    private func resetDailyAIQuotaIfNeeded() {
        let today = Self.todayDateString()
        guard settings.dailyAICallDate != today else { return }
        settings.dailyAutoFillCount = 0
        settings.dailyEchoCount = 0
        settings.dailyAICallDate = today
        persist()
    }

    /// Remaining free auto-fill credits for today (never negative).
    var remainingDailyAutoFills: Int {
        max(0, AppSettings.dailyAutoFillLimit - settings.dailyAutoFillCount)
    }

    /// Remaining free Echo generate credits for today (never negative).
    var remainingDailyEchos: Int {
        max(0, AppSettings.dailyEchoLimit - settings.dailyEchoCount)
    }

    /// Call after a successful auto-fill (bolt button). Background expansions must NOT call this.
    func consumeAutoFillCredit() {
        markStateMutation()
        resetDailyAIQuotaIfNeeded()
        guard remainingDailyAutoFills > 0 else { return }
        settings.dailyAutoFillCount += 1
        persist()
    }

    /// Call after a successful Echo story generation.
    func consumeEchoCredit() {
        markStateMutation()
        resetDailyAIQuotaIfNeeded()
        guard remainingDailyEchos > 0 else { return }
        settings.dailyEchoCount += 1
        persist()
    }

    func closeWalkthrough(goToAdd: Bool) {
        markStateMutation()
        showWalkthrough = false
        settings.onboardingSeen = true
        currentScreen = goToAdd ? .add : .dashboard
        persist()
    }

    func replayWalkthrough() {
        showWalkthrough = true
    }

    func resetAllData() {
        markStateMutation()
        vocab = []
        recentEchos = []
        favoriteEchos = []
        echoLabRuns = []
        echoLabLibrary = []
        settings = .default
        currentScreen = .dashboard
        showWalkthrough = true
        persist()
    }

    func saveEchoLabRun(_ run: EchoLabRun) {
        markStateMutation()
        echoLabRuns = Self.normalizedEchoLabRuns([run] + echoLabRuns)
        persist()
    }

    func saveEchoLabSentenceToLibrary(_ sentence: EchoLabSentence) {
        markStateMutation()
        guard let cleanedSentence = sentence.normalizedForLearning() else {
            return
        }
        guard !echoLabLibrary.contains(where: { $0.sentence.fingerprint == cleanedSentence.fingerprint }) else {
            return
        }
        let item = EchoLabLibraryItem(
            id: UUID().uuidString,
            sentence: cleanedSentence,
            savedAt: Int64(Date().timeIntervalSince1970 * 1000)
        )
        echoLabLibrary = Self.normalizedEchoLabLibrary([item] + echoLabLibrary)
        persist()
    }

    func deleteEchoLabLibraryItem(id: String) {
        markStateMutation()
        echoLabLibrary.removeAll { $0.id == id }
        persist()
    }

    func addWord(_ draft: WordDraft) {
        markStateMutation()
        let entry = WordEntry(
            id: UUID().uuidString,
            word: draft.word,
            translation: draft.translation,
            sampleUsage: draft.sampleUsage.isEmpty ? nil : draft.sampleUsage,
            sampleUsageTranslation: draft.sampleUsageTranslation.isEmpty ? nil : draft.sampleUsageTranslation,
            context: draft.context.isEmpty ? nil : draft.context,
            language: draft.language,
            createdAt: Int64(Date().timeIntervalSince1970 * 1000),
            tags: draft.tags,
            grammar: draft.grammar?.normalized(for: draft.language),
            aiExpansion: nil
        )

        vocab.insert(entry, at: 0)
        updateStreakAfterCapture()
        persist()

        Task {
            do {
                let expansion = try await aiClient.expandWord(entry.word, entry.language)
                if let idx = vocab.firstIndex(where: { $0.id == entry.id }) {
                    vocab[idx].aiExpansion = expansion
                    if vocab[idx].grammar?.hasContent != true {
                        vocab[idx].grammar = expansion.grammar?.normalized(for: entry.language)
                    }
                    persist()
                }
            } catch {
                if aiClient.isQuotaExceededError(error) {
                    markAIQuotaExceeded()
                }
            }
        }
    }

    func deleteWord(_ id: String) {
        markStateMutation()
        vocab.removeAll { $0.id == id }
        persist()
    }

    func normalizeWordBookCapitalization() {
        markStateMutation()
        var didChange = false

        for index in vocab.indices {
            let normalizedWord = Self.lowercasedLeadingCharacter(vocab[index].word)
            if normalizedWord != vocab[index].word {
                vocab[index].word = normalizedWord
                didChange = true
            }
        }

        // For Dutch entries: strip "de "/"het " prefix from word field and store in grammar.article
        for index in vocab.indices where vocab[index].language == "Dutch" {
            let word = vocab[index].word
            let lowercased = word.lowercased()

            let articlePrefix: String
            let prefixLength: Int
            if lowercased.hasPrefix("de ") {
                articlePrefix = "de"
                prefixLength = 3
            } else if lowercased.hasPrefix("het ") {
                articlePrefix = "het"
                prefixLength = 4
            } else {
                continue
            }

            let strippedWord = String(word.dropFirst(prefixLength))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !strippedWord.isEmpty else { continue }

            var updatedGrammar = vocab[index].grammar ?? WordGrammarInfo()
            if updatedGrammar.article.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                updatedGrammar.article = articlePrefix
            }
            if updatedGrammar.partOfSpeech == nil {
                updatedGrammar.partOfSpeech = .noun
            }

            vocab[index].word = strippedWord
            vocab[index].grammar = updatedGrammar
            didChange = true
        }

        if didChange {
            persist()
        }
    }

    @discardableResult
    func refreshWordBook() async throws -> Int {
        guard !settings.aiQuotaExceeded else {
            throw AIServiceError(
                code: .quotaExceeded,
                message: I18n.t(locale, "detail_refresh_failed_quota")
            )
        }

        let ids = vocab.map(\.id)
        var refreshedCount = 0

        for id in ids {
            try Task.checkCancellation()

            guard remainingDailyAutoFills > 0 else {
                if refreshedCount == 0 {
                    throw AIServiceError(
                        code: .quotaExceeded,
                        message: I18n.t(
                            locale,
                            "detail_refresh_failed_daily_limit",
                            ["limit": AppSettings.dailyAutoFillLimit]
                        )
                    )
                }
                break
            }

            do {
                _ = try await refreshWordDetails(id)
                refreshedCount += 1
            } catch {
                if refreshedCount == 0 {
                    throw error
                }
                break
            }
        }

        return refreshedCount
    }

    func editWord(_ id: String, updatedDraft: WordDraft) {
        markStateMutation()
        guard let idx = vocab.firstIndex(where: { $0.id == id }) else { return }
        let old = vocab[idx]

        func trimmed(_ s: String) -> String? {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? nil : t
        }

        let trimWord = updatedDraft.word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimWord.isEmpty else { return }

        vocab[idx] = WordEntry(
            id: old.id,
            word: trimWord,
            translation: trimmed(updatedDraft.translation) ?? "...",
            sampleUsage: trimmed(updatedDraft.sampleUsage),
            sampleUsageTranslation: trimmed(updatedDraft.sampleUsageTranslation),
            context: trimmed(updatedDraft.context),
            language: old.language,
            createdAt: old.createdAt,
            tags: updatedDraft.tags.compactMap { trimmed($0) },
            grammar: updatedDraft.grammar?.normalized(for: old.language),
            aiExpansion: old.aiExpansion
        )
        persist()
    }

    func refreshWordDetails(_ id: String) async throws -> WordEntry {
        guard !settings.aiQuotaExceeded else {
            throw AIServiceError(
                code: .quotaExceeded,
                message: I18n.t(locale, "detail_refresh_failed_quota")
            )
        }

        guard remainingDailyAutoFills > 0 else {
            throw AIServiceError(
                code: .quotaExceeded,
                message: I18n.t(
                    locale,
                    "detail_refresh_failed_daily_limit",
                    ["limit": AppSettings.dailyAutoFillLimit]
                )
            )
        }

        guard let idx = vocab.firstIndex(where: { $0.id == id }) else {
            throw AIServiceError(
                code: .upstream,
                message: I18n.t(locale, "detail_refresh_failed_missing")
            )
        }

        let existing = vocab[idx]

        func trimmed(_ value: String?) -> String? {
            guard let value else { return nil }
            let cleaned = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return cleaned.isEmpty ? nil : cleaned
        }

        do {
            let refreshedResult = try await aiClient.refreshWordDetails(
                existing.word,
                existing.language,
                locale,
                settings.proficiencyLevel
            )

            let refreshedGrammar =
                refreshedResult.grammar?.normalized(for: existing.language)
                ?? existing.grammar?.normalized(for: existing.language)

            let refreshedExampleSentence =
                trimmed(refreshedResult.exampleSentence)
                ?? trimmed(refreshedResult.sampleUsage)
                ?? existing.aiExpansion?.exampleSentence
                ?? ""

            let refreshedExampleClauses = refreshedResult.exampleClauses
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }

            let refreshedExpansion = WordEntry.AIExpansion(
                exampleSentence: refreshedExampleSentence,
                etymology: trimmed(refreshedResult.etymology) ?? existing.aiExpansion?.etymology,
                synonyms: refreshedResult.synonyms.isEmpty ? (existing.aiExpansion?.synonyms ?? []) : refreshedResult.synonyms,
                grammar: refreshedGrammar,
                exampleClauses: refreshedExampleClauses.isEmpty ? (existing.aiExpansion?.exampleClauses ?? []) : refreshedExampleClauses
            )

            let updated = WordEntry(
                id: existing.id,
                word: existing.word,
                translation: trimmed(refreshedResult.translation) ?? existing.translation,
                sampleUsage: trimmed(refreshedResult.sampleUsage) ?? existing.sampleUsage,
                sampleUsageTranslation: trimmed(refreshedResult.sampleUsageTranslation) ?? existing.sampleUsageTranslation,
                context: existing.context,
                language: existing.language,
                createdAt: existing.createdAt,
                tags: existing.tags,
                grammar: refreshedGrammar,
                aiExpansion: refreshedExpansion
            )

            markStateMutation()
            vocab[idx] = updated
            persist()
            consumeAutoFillCredit()
            return updated
        } catch {
            if aiClient.isQuotaExceededError(error) {
                markAIQuotaExceeded()
                throw AIServiceError(
                    code: .quotaExceeded,
                    message: I18n.t(locale, "detail_refresh_failed_quota")
                )
            }
            throw error
        }
    }

    @discardableResult
    func saveGeneratedEcho(story: String, language: String, selectedWords: [WordEntry]) -> EchoStory {
        markStateMutation()
        let parsed = UIHelpers.splitEchoStory(story)
        let echo = EchoStory(
            id: UUID().uuidString,
            language: language,
            sourceStory: parsed.source,
            englishStory: parsed.english,
            selectedWordIDs: selectedWords.map(\.id),
            selectedWords: selectedWords.map(\.word),
            createdAt: Int64(Date().timeIntervalSince1970 * 1000)
        )
        recentEchos = Self.normalizedRecentEchos([echo] + recentEchos)
        persist()
        return echo
    }

    @discardableResult
    func toggleFavoriteEcho(id: String) -> Bool {
        markStateMutation()

        if let index = favoriteEchos.firstIndex(where: { $0.id == id }) {
            favoriteEchos.remove(at: index)
            persist()
            return true
        }

        guard let candidate = recentEchos.first(where: { $0.id == id }) else {
            return false
        }
        guard favoriteEchos.count < 5 else {
            return false
        }

        favoriteEchos = Self.normalizedFavoriteEchos([candidate] + favoriteEchos)
        persist()
        return true
    }

    func deleteEcho(id: String) {
        markStateMutation()
        recentEchos.removeAll { $0.id == id }
        favoriteEchos.removeAll { $0.id == id }
        persist()
    }

    func deleteAllEchos() {
        markStateMutation()
        recentEchos = []
        favoriteEchos = []
        persist()
    }

    func exportAllKnots() -> URL? {
        exportKnots(format: .json)
    }

    func exportAllKnotsPDF() -> URL? {
        exportKnots(format: .pdf)
    }

    func exportKnots(format: ExportFormat) -> URL? {
        let now = Date()
        let snapshot = makeExportSnapshot(now: now)

        switch format {
        case .json:
            return writeJSONExport(snapshot: snapshot, now: now)
        case .pdf:
            return writePDFExport(snapshot: snapshot, now: now)
        }
    }

    private func makeExportSnapshot(now: Date) -> KnotExportSnapshot {
        let isoFormatter = ISO8601DateFormatter()
        let sortedVocab = vocab
        let languageCounts = Dictionary(grouping: sortedVocab, by: \.language)
            .map { KnotExportSnapshot.LanguageSummary(language: $0.key, count: $0.value.count) }
            .sorted { lhs, rhs in
                if lhs.count == rhs.count {
                    return lhs.language < rhs.language
                }
                return lhs.count > rhs.count
            }

        return KnotExportSnapshot(
            format: "echoknot.export.v2",
            exportedAt: isoFormatter.string(from: now),
            summary: KnotExportSnapshot.Summary(
                totalKnots: sortedVocab.count,
                totalRecentEchos: recentEchos.count,
                totalFavoriteEchos: favoriteEchos.count,
                languages: languageCounts
            ),
            settings: settings,
            knots: sortedVocab.map { entry in
                KnotExportSnapshot.ExportedKnot(
                    id: entry.id,
                    language: entry.language,
                    word: entry.word,
                    translation: entry.translation,
                    sampleUsage: entry.sampleUsage,
                    sampleUsageTranslation: entry.sampleUsageTranslation,
                    context: entry.context,
                    tags: entry.tags,
                    capturedAtMs: entry.createdAt,
                    capturedAtISO8601: isoFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(entry.createdAt) / 1000)),
                    aiContext: entry.aiExpansion
                )
            },
            echoes: KnotExportSnapshot.EchoSection(
                recent: recentEchos.map { echo in
                    KnotExportSnapshot.ExportedEcho(
                        id: echo.id,
                        language: echo.language,
                        sourceStory: echo.sourceStory,
                        englishStory: echo.englishStory,
                        selectedWordIDs: echo.selectedWordIDs,
                        selectedWords: echo.selectedWords,
                        createdAtMs: echo.createdAt,
                        createdAtISO8601: isoFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(echo.createdAt) / 1000))
                    )
                },
                favorites: favoriteEchos.map { echo in
                    KnotExportSnapshot.ExportedEcho(
                        id: echo.id,
                        language: echo.language,
                        sourceStory: echo.sourceStory,
                        englishStory: echo.englishStory,
                        selectedWordIDs: echo.selectedWordIDs,
                        selectedWords: echo.selectedWords,
                        createdAtMs: echo.createdAt,
                        createdAtISO8601: isoFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(echo.createdAt) / 1000))
                    )
                }
            )
        )
    }

    private func writeJSONExport(snapshot: KnotExportSnapshot, now: Date) -> URL? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]

        guard let data = try? encoder.encode(snapshot) else { return nil }
        let fileURL = exportFileURL(fileExtension: "json", now: now)

        do {
            try createExportDirectoryIfNeeded()
            try data.write(to: fileURL, options: .atomic)
            return fileURL
        } catch {
            return nil
        }
    }

    private func writePDFExport(snapshot: KnotExportSnapshot, now: Date) -> URL? {
        let content = makePDFContent(snapshot: snapshot)
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let margin: CGFloat = 40
        let availableWidth = pageRect.width - (margin * 2)
        let titleAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 20, weight: .bold),
            .foregroundColor: UIColor.label
        ]
        let headingAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 13, weight: .semibold),
            .foregroundColor: UIColor.label
        ]
        let bodyAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 11, weight: .regular),
            .foregroundColor: UIColor.secondaryLabel
        ]

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        let data = renderer.pdfData { context in
            var y = margin
            let maxY = pageRect.height - margin

            func beginPage() {
                context.beginPage()
                y = margin
            }

            beginPage()

            for block in content {
                let attributes: [NSAttributedString.Key: Any]
                switch block.style {
                case .title:
                    attributes = titleAttributes
                case .heading:
                    attributes = headingAttributes
                case .body:
                    attributes = bodyAttributes
                }

                let rect = NSString(string: block.text).boundingRect(
                    with: CGSize(width: availableWidth, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attributes,
                    context: nil
                )
                let height = max(ceil(rect.height), 15)

                if y + height > maxY {
                    beginPage()
                }

                NSString(string: block.text).draw(
                    with: CGRect(x: margin, y: y, width: availableWidth, height: height),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attributes,
                    context: nil
                )
                y += height + block.spacingAfter
            }
        }

        let fileURL = exportFileURL(fileExtension: "pdf", now: now)
        do {
            try createExportDirectoryIfNeeded()
            try data.write(to: fileURL, options: .atomic)
            return fileURL
        } catch {
            return nil
        }
    }

    private func exportFileURL(fileExtension: String, now: Date) -> URL {
        let timestamp = Int64(now.timeIntervalSince1970)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("echoknot-exports", isDirectory: true)
        return folder.appendingPathComponent("echoknot-export-\(timestamp).\(fileExtension)")
    }

    private func createExportDirectoryIfNeeded() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("echoknot-exports", isDirectory: true)
        if !FileManager.default.fileExists(atPath: folder.path) {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
    }

    private struct PDFContentBlock {
        enum Style {
            case title
            case heading
            case body
        }

        let text: String
        let style: Style
        let spacingAfter: CGFloat
    }

    private func makePDFContent(snapshot: KnotExportSnapshot) -> [PDFContentBlock] {
        var blocks: [PDFContentBlock] = [
            PDFContentBlock(text: "Echoknot Export", style: .title, spacingAfter: 8),
            PDFContentBlock(text: "Exported at: \(snapshot.exportedAt)", style: .body, spacingAfter: 12),
            PDFContentBlock(text: "Summary", style: .heading, spacingAfter: 6),
            PDFContentBlock(text: "Knots: \(snapshot.summary.totalKnots)", style: .body, spacingAfter: 2),
            PDFContentBlock(text: "Recent echoes: \(snapshot.summary.totalRecentEchos)", style: .body, spacingAfter: 2),
            PDFContentBlock(text: "Favorite echoes: \(snapshot.summary.totalFavoriteEchos)", style: .body, spacingAfter: 8),
            PDFContentBlock(text: "App language: \(snapshot.settings.appLanguage.rawValue) | Target language: \(snapshot.settings.targetLanguage)", style: .body, spacingAfter: 12),
            PDFContentBlock(text: "Knots", style: .heading, spacingAfter: 6)
        ]

        if snapshot.knots.isEmpty {
            blocks.append(PDFContentBlock(text: "No knots captured yet.", style: .body, spacingAfter: 10))
        } else {
            for (index, knot) in snapshot.knots.enumerated() {
                blocks.append(PDFContentBlock(
                    text: "\(index + 1). [\(knot.language)] \(knot.word) -> \(knot.translation)",
                    style: .body,
                    spacingAfter: 2
                ))
                if let sample = knot.sampleUsage, !sample.isEmpty {
                    blocks.append(PDFContentBlock(text: "Sample: \(sample)", style: .body, spacingAfter: 2))
                }
                if let context = knot.context, !context.isEmpty {
                    blocks.append(PDFContentBlock(text: "Anchor: \(context)", style: .body, spacingAfter: 2))
                }
                blocks.append(PDFContentBlock(text: "Captured: \(knot.capturedAtISO8601)", style: .body, spacingAfter: 6))
            }
        }

        blocks.append(PDFContentBlock(text: "Favorite Echoes", style: .heading, spacingAfter: 6))
        if snapshot.echoes.favorites.isEmpty {
            blocks.append(PDFContentBlock(text: "No favorite echoes saved.", style: .body, spacingAfter: 10))
        } else {
            for (index, echo) in snapshot.echoes.favorites.enumerated() {
                blocks.append(PDFContentBlock(
                    text: "\(index + 1). [\(echo.language)] \(echo.sourceStory)",
                    style: .body,
                    spacingAfter: 2
                ))
                if !echo.englishStory.isEmpty {
                    blocks.append(PDFContentBlock(text: "English: \(echo.englishStory)", style: .body, spacingAfter: 2))
                }
                blocks.append(PDFContentBlock(text: "Saved: \(echo.createdAtISO8601)", style: .body, spacingAfter: 6))
            }
        }

        blocks.append(PDFContentBlock(text: "Recent Echoes", style: .heading, spacingAfter: 6))
        if snapshot.echoes.recent.isEmpty {
            blocks.append(PDFContentBlock(text: "No recent echoes yet.", style: .body, spacingAfter: 0))
        } else {
            for (index, echo) in snapshot.echoes.recent.enumerated() {
                blocks.append(PDFContentBlock(
                    text: "\(index + 1). [\(echo.language)] \(echo.sourceStory)",
                    style: .body,
                    spacingAfter: 2
                ))
                if !echo.englishStory.isEmpty {
                    blocks.append(PDFContentBlock(text: "English: \(echo.englishStory)", style: .body, spacingAfter: 2))
                }
                blocks.append(PDFContentBlock(text: "Saved: \(echo.createdAtISO8601)", style: .body, spacingAfter: 6))
            }
        }

        return blocks
    }

    private func persist(skipCloudSync: Bool = false) {
        guard initialized else { return }
        persistSequence += 1
        let sequence = persistSequence
        let snapshot = currentSnapshot()
        Task { [stateStore] in
            await stateStore.saveAppState(snapshot, sequence: sequence)
        }

        guard !skipCloudSync else { return }
        scheduleCloudUpload(with: snapshot)
    }

    func flushPersistence() async {
        guard initialized else { return }
        persistSequence += 1
        let sequence = persistSequence
        let snapshot = currentSnapshot()
        await stateStore.saveAppState(snapshot, sequence: sequence)
    }

    private func loadState() async {
        let state = await stateStore.loadAppState()
        if !didMutateBeforeHydration {
            applyLoadedState(state)
        }
        hasHydrated = true
        initialized = true
        // Roll over the daily counter if the device date has changed since last launch.
        resetDailyAIQuotaIfNeeded()
        if accountSession.isSignedIn {
            syncNow()
        }
    }

    private func markStateMutation() {
        if !hasHydrated {
            didMutateBeforeHydration = true
        }
        settings.lastMutationAtMs = Self.currentTimeMs()
    }

    private func currentSnapshot() -> PersistedState {
        PersistedState(
            vocab: vocab,
            settings: settings,
            recentEchos: recentEchos,
            favoriteEchos: favoriteEchos,
            echoLabRuns: echoLabRuns,
            echoLabLibrary: echoLabLibrary
        )
    }

    private func applyLoadedState(_ state: PersistedState) {
        vocab = state.vocab.sorted { $0.createdAt > $1.createdAt }
        settings = state.settings
        recentEchos = Self.normalizedRecentEchos(state.recentEchos)
        favoriteEchos = Self.normalizedFavoriteEchos(state.favoriteEchos)
        echoLabRuns = Self.normalizedEchoLabRuns(state.echoLabRuns)
        echoLabLibrary = Self.normalizedEchoLabLibrary(state.echoLabLibrary)
        showWalkthrough = !state.settings.onboardingSeen
    }

    private func startAuthObservationIfNeeded() {
        guard !hasStartedObservingAuth else { return }
        hasStartedObservingAuth = true
        authService.startObserving { [weak self] session in
            self?.handleAccountSessionChange(session)
        }
    }

    private func startPremiumObservationIfNeeded() {
        guard !hasStartedObservingPremium else { return }
        hasStartedObservingPremium = true
        premiumService.startObserving { [weak self] state in
            self?.handlePremiumAccessStateChange(state)
        }
    }

    private func handleAccountSessionChange(_ session: AppAccountSession) {
        accountSession = session

        switch session {
        case .signedOut:
            pendingCloudUploadTask?.cancel()
            cloudSyncState = .localOnly
        case .signedIn:
            cloudSyncState = initialized ? .syncing : cloudSyncState
            if initialized {
                syncNow()
            }
        }
    }

    private func handlePremiumAccessStateChange(_ state: PremiumAccessState) {
        premiumAccessState = state

        if state.hasPremiumAccess {
            if initialized, accountSession.isSignedIn {
                cloudSyncState = .syncing
                syncNow()
            }
            return
        }

        pendingCloudUploadTask?.cancel()
        cloudSyncState = .localOnly
        if accountSession.isSignedIn {
            signOut()
        }
    }

    private func scheduleCloudUpload(with snapshot: PersistedState) {
        guard premiumAccessState.hasPremiumAccess else { return }
        guard let profile = accountSession.profile else { return }

        pendingCloudUploadTask?.cancel()
        cloudSyncState = .syncing
        pendingCloudUploadTask = Task { [cloudSyncService] in
            try? await Task.sleep(nanoseconds: Self.cloudSyncDebounceNs)
            guard !Task.isCancelled else { return }

            do {
                let syncedState = try await withThrowingTaskGroup(of: PersistedState.self) { group in
                    group.addTask { try await cloudSyncService.upload(profile: profile, state: snapshot) }
                    group.addTask {
                        try await Task.sleep(for: .seconds(30))
                        throw AppControllerError.syncTimeout
                    }
                    let result = try await group.next()!
                    group.cancelAll()
                    return result
                }
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    settings.lastCloudSyncAtMs = syncedState.settings.lastCloudSyncAtMs
                    cloudSyncState = .synced
                    persist(skipCloudSync: true)
                }
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    cloudSyncState = .failed(error.localizedDescription)
                }
            }
        }
    }

    private static func normalizedRecentEchos(_ echos: [EchoStory]) -> [EchoStory] {
        normalizedUniqueEchos(echos, maxCount: 5)
    }

    private static func normalizedFavoriteEchos(_ echos: [EchoStory]) -> [EchoStory] {
        normalizedUniqueEchos(echos, maxCount: 5)
    }

    private static func normalizedEchoLabRuns(_ runs: [EchoLabRun]) -> [EchoLabRun] {
        let sorted = runs.sorted { $0.createdAt > $1.createdAt }
        var seen = Set<String>()
        var unique: [EchoLabRun] = []

        for run in sorted {
            guard !seen.contains(run.id) else { continue }
            let cleanedSentences = run.sentences.compactMap { $0.normalizedForLearning() }
            guard !cleanedSentences.isEmpty else { continue }
            seen.insert(run.id)
            var cleanedRun = run
            cleanedRun.sentences = cleanedSentences
            unique.append(cleanedRun)
            if unique.count == 30 {
                break
            }
        }
        return unique
    }

    private static func normalizedEchoLabLibrary(_ items: [EchoLabLibraryItem]) -> [EchoLabLibraryItem] {
        let sorted = items.sorted { $0.savedAt > $1.savedAt }
        var seenFingerprints = Set<String>()
        var unique: [EchoLabLibraryItem] = []

        for item in sorted {
            guard let cleanedSentence = item.sentence.normalizedForLearning() else { continue }
            var cleanedItem = item
            cleanedItem.sentence = cleanedSentence

            let fingerprint = cleanedItem.sentence.fingerprint
            guard !seenFingerprints.contains(fingerprint) else { continue }
            seenFingerprints.insert(fingerprint)
            unique.append(cleanedItem)
            if unique.count == 300 {
                break
            }
        }
        return unique
    }

    private static func lowercasedLeadingCharacter(_ value: String) -> String {
        guard let first = value.first else { return value }
        let lowered = String(first).lowercased()
        guard lowered != String(first) else { return value }
        return lowered + value.dropFirst()
    }

    private static func normalizedUniqueEchos(_ echos: [EchoStory], maxCount: Int) -> [EchoStory] {
        let sorted = echos.sorted { $0.createdAt > $1.createdAt }
        var seen = Set<String>()
        var unique: [EchoStory] = []

        for echo in sorted {
            guard !seen.contains(echo.id) else { continue }
            seen.insert(echo.id)
            unique.append(echo)
            if unique.count == maxCount {
                break
            }
        }

        return unique
    }
}

private struct KnotExportSnapshot: Codable {
    struct Summary: Codable {
        let totalKnots: Int
        let totalRecentEchos: Int
        let totalFavoriteEchos: Int
        let languages: [LanguageSummary]
    }

    struct LanguageSummary: Codable {
        let language: String
        let count: Int
    }

    struct ExportedKnot: Codable {
        let id: String
        let language: String
        let word: String
        let translation: String
        let sampleUsage: String?
        let sampleUsageTranslation: String?
        let context: String?
        let tags: [String]
        let capturedAtMs: Int64
        let capturedAtISO8601: String
        let aiContext: WordEntry.AIExpansion?
    }

    struct ExportedEcho: Codable {
        let id: String
        let language: String
        let sourceStory: String
        let englishStory: String
        let selectedWordIDs: [String]
        let selectedWords: [String]
        let createdAtMs: Int64
        let createdAtISO8601: String
    }

    struct EchoSection: Codable {
        let recent: [ExportedEcho]
        let favorites: [ExportedEcho]
    }

    let format: String
    let exportedAt: String
    let summary: Summary
    let settings: AppSettings
    let knots: [ExportedKnot]
    let echoes: EchoSection
}
