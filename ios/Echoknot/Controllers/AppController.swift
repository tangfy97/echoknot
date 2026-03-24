import Foundation
import SwiftUI
import UIKit

@MainActor
final class AppController: ObservableObject {
    enum Screen: String {
        case dashboard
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

    @Published var vocab: [WordEntry] = []
    @Published var settings: AppSettings = .default
    @Published var recentEchos: [EchoStory] = []
    @Published var favoriteEchos: [EchoStory] = []
    @Published var echoLabRuns: [EchoLabRun] = []
    @Published var echoLabLibrary: [EchoLabLibraryItem] = []
    @Published var showWalkthrough = false
    @Published var currentScreen: Screen = .dashboard

    private let stateStore: any AppStateStore
    private let aiClient: AIClient
    private var initialized = false
    private var hasStartedLoading = false
    private var didMutateBeforeHydration = false
    private var persistSequence: UInt64 = 0

    var locale: AppLocale {
        I18n.resolveLocale(settings.appLanguage)
    }

    init(
        stateStore: any AppStateStore = AppStorage.shared,
        aiClient: AIClient = .live,
        initialState: PersistedState? = nil
    ) {
        self.stateStore = stateStore
        self.aiClient = aiClient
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
        Task { await loadState() }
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

    /// Today's date as a "yyyy-MM-dd" string in the device's local timezone.
    private static func todayDateString() -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone.current
        return fmt.string(from: Date())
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
            aiExpansion: nil
        )

        vocab.insert(entry, at: 0)
        persist()

        Task {
            do {
                let expansion = try await aiClient.expandWord(entry.word, entry.language)
                if let idx = vocab.firstIndex(where: { $0.id == entry.id }) {
                    vocab[idx].aiExpansion = expansion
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
            aiExpansion: old.aiExpansion
        )
        persist()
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

    private func persist() {
        guard initialized else { return }
        persistSequence += 1
        let sequence = persistSequence
        let snapshot = PersistedState(
            vocab: vocab,
            settings: settings,
            recentEchos: recentEchos,
            favoriteEchos: favoriteEchos,
            echoLabRuns: echoLabRuns,
            echoLabLibrary: echoLabLibrary
        )
        Task { [stateStore] in
            await stateStore.saveAppState(snapshot, sequence: sequence)
        }
    }

    func flushPersistence() async {
        guard initialized else { return }
        persistSequence += 1
        let sequence = persistSequence
        let snapshot = PersistedState(
            vocab: vocab,
            settings: settings,
            recentEchos: recentEchos,
            favoriteEchos: favoriteEchos,
            echoLabRuns: echoLabRuns,
            echoLabLibrary: echoLabLibrary
        )
        await stateStore.saveAppState(snapshot, sequence: sequence)
    }

    private func loadState() async {
        let state = await stateStore.loadAppState()
        if !didMutateBeforeHydration {
            vocab = state.vocab.sorted { $0.createdAt > $1.createdAt }
            settings = state.settings
            recentEchos = Self.normalizedRecentEchos(state.recentEchos)
            favoriteEchos = Self.normalizedFavoriteEchos(state.favoriteEchos)
            echoLabRuns = Self.normalizedEchoLabRuns(state.echoLabRuns)
            echoLabLibrary = Self.normalizedEchoLabLibrary(state.echoLabLibrary)
            showWalkthrough = !state.settings.onboardingSeen
        }
        initialized = true
        // Roll over the daily counter if the device date has changed since last launch.
        resetDailyAIQuotaIfNeeded()
    }

    private func markStateMutation() {
        if initialized {
            didMutateBeforeHydration = true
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
