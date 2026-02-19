import SwiftUI

struct EchoView: View {
    let vocab: [WordEntry]
    let aiQuotaExceeded: Bool
    let targetLanguage: String
    let proficiencyLevel: AppProficiencyLevel
    let recentEchos: [EchoStory]
    let favoriteEchos: [EchoStory]
    let locale: AppLocale
    let onQuotaExceeded: () -> Void
    let onSaveGeneratedEcho: (String, String, [WordEntry]) -> EchoStory
    let onToggleFavoriteEcho: (String) -> Bool

    @State private var activeEcho: EchoStory?
    @State private var loading = false
    @State private var selected: Set<String> = []
    @State private var showCostPopover = false
    @State private var orderedEntries: [WordEntry] = []
    @State private var entriesByID: [String: WordEntry] = [:]
    @State private var expandedChooseKnots = false
    @State private var favoriteStatusText: String?
    @State private var storyHighlightTermsCache: [String] = []

    init(
        vocab: [WordEntry],
        aiQuotaExceeded: Bool,
        targetLanguage: String,
        proficiencyLevel: AppProficiencyLevel = .beginnerA2,
        recentEchos: [EchoStory] = [],
        favoriteEchos: [EchoStory] = [],
        locale: AppLocale,
        onQuotaExceeded: @escaping () -> Void,
        onSaveGeneratedEcho: @escaping (String, String, [WordEntry]) -> EchoStory = { story, language, selectedWords in
            let parsed = UIHelpers.splitEchoStory(story)
            return EchoView.makePreviewEcho(
                id: UUID().uuidString,
                language: language,
                sourceStory: parsed.source,
                englishStory: parsed.english,
                selectedWordIDs: selectedWords.map(\.id),
                selectedWords: selectedWords.map(\.word)
            )
        },
        onToggleFavoriteEcho: @escaping (String) -> Bool = { _ in false },
        initialEcho: EchoStory? = nil,
        initialStory: String? = nil,
        initialSelected: Set<String> = []
    ) {
        self.vocab = vocab
        self.aiQuotaExceeded = aiQuotaExceeded
        self.targetLanguage = targetLanguage
        self.proficiencyLevel = proficiencyLevel
        self.recentEchos = recentEchos
        self.favoriteEchos = favoriteEchos
        self.locale = locale
        self.onQuotaExceeded = onQuotaExceeded
        self.onSaveGeneratedEcho = onSaveGeneratedEcho
        self.onToggleFavoriteEcho = onToggleFavoriteEcho
        if let initialEcho {
            _activeEcho = State(initialValue: initialEcho)
        } else if let initialStory {
            let parsed = UIHelpers.splitEchoStory(initialStory)
            _activeEcho = State(initialValue: Self.makePreviewEcho(
                id: "preview-\(UUID().uuidString)",
                language: targetLanguage,
                sourceStory: parsed.source,
                englishStory: parsed.english
            ))
        } else {
            _activeEcho = State(initialValue: nil)
        }
        _selected = State(initialValue: initialSelected)
    }

    private var selectedWords: [WordEntry] {
        EchoSelectionEngine.selectedWords(from: selected, orderedEntries: orderedEntries)
    }

    private var activeSelectionLanguage: String? {
        EchoSelectionEngine.activeSelectionLanguage(from: selectedWords)
    }

    private var hasMixedLanguageSelection: Bool {
        EchoSelectionEngine.hasMixedLanguageSelection(from: selectedWords)
    }

    private var selectedTerms: [String] {
        selectedWords.map(\.word)
    }

    private var storyHighlightTerms: [String] {
        storyHighlightTermsCache
    }

    private var parsedStory: (source: String, translation: String)? {
        guard let activeEcho else { return nil }
        return (activeEcho.sourceStory, activeEcho.englishStory)
    }

    private var visibleEntries: [WordEntry] {
        if expandedChooseKnots {
            return orderedEntries
        }
        return Array(orderedEntries.prefix(5))
    }

    private var canToggleChooseKnots: Bool {
        orderedEntries.count > 5
    }

    private var denseListMode: Bool {
        orderedEntries.count >= 40
    }

    private var canGenerate: Bool {
        !(aiQuotaExceeded || loading || selectedWords.count < 3 || hasMixedLanguageSelection)
    }

    private var activeEchoIsFavorite: Bool {
        guard let activeEcho else { return false }
        return favoriteEchos.contains(where: { $0.id == activeEcho.id })
    }

    private var canToggleActiveFavorite: Bool {
        guard let activeEcho else { return false }
        return recentEchos.contains(where: { $0.id == activeEcho.id }) || favoriteEchos.contains(where: { $0.id == activeEcho.id })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(I18n.t(locale, "echo_title"))
                        .font(AppTheme.pageHeaderFont)
                        .tracking(0.4)
                    Text(I18n.t(locale, "echo_subtitle"))
                        .font(AppTheme.pageSubtitleFont)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Text(I18n.t(locale, "echo_quick_select"))
                            .font(.headline)
                        InfoHintView(label: I18n.t(locale, "echo_quick_select"), text: I18n.t(locale, "hint_quick_select"))
                    }

                    FlowButtonLayout {
                        quickButton(I18n.t(locale, "echo_recent5"), action: selectRecent)
                        quickButton(I18n.t(locale, "echo_today"), action: selectToday)
                        quickButton(I18n.t(locale, "echo_yesterday"), action: selectYesterday)
                        quickButton(I18n.t(locale, "echo_random5"), action: selectRandom)
                    }
                }
                .flatCard()

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        HStack(spacing: 6) {
                            Text(I18n.t(locale, "echo_choose_knots"))
                                .font(.headline)
                            if canToggleChooseKnots {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.18)) {
                                        expandedChooseKnots.toggle()
                                    }
                                } label: {
                                    Image(systemName: expandedChooseKnots ? "chevron.up" : "chevron.down")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(AppTheme.textSecondary)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 6)
                                        .liquidPill(cornerRadius: 8)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(I18n.t(locale, "echo_toggle_list"))
                            }
                        }
                        Spacer()
                        Text(I18n.t(locale, "echo_selected_count", ["count": selectedWords.count]))
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                    }

                    LazyVStack(spacing: 8) {
                        ForEach(visibleEntries) { entry in
                            let checked = selected.contains(entry.id)
                            let lockedOut = activeSelectionLanguage != nil && entry.language != activeSelectionLanguage
                            Button {
                                toggleSelection(entry.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 8) {
                                        KnotLinkedPairView(
                                            source: entry.word,
                                            target: entry.translation,
                                            sourceFont: .subheadline.weight(.semibold),
                                            targetFont: .subheadline.weight(.semibold),
                                            sourceColor: AppTheme.orange,
                                            targetColor: AppTheme.textPrimary,
                                            lineLimit: 1,
                                            symbolSize: 12,
                                            useLiquidGlassConnector: !denseListMode
                                        )
                                        languageBadge(for: entry)
                                    }
                                    let anchor = UIHelpers.getAnchor(entry)
                                    let anchorLabel = anchor == "No anchor" ? I18n.t(locale, "no_memory_anchor") : anchor
                                    Text("\(UIHelpers.formatDate(entry.createdAt, locale: locale)) · \(anchorLabel)")
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.textSecondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(11)
                                .background(
                                    Group {
                                        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        if denseListMode {
                                            shape.fill(AppTheme.cardBackground.opacity(0.9))
                                        } else {
                                            shape.fill(.ultraThinMaterial)
                                        }
                                    }
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(checked ? AppTheme.orange : AppTheme.cardBorder, lineWidth: checked ? 1.4 : 1)
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(lockedOut)
                            .opacity(lockedOut ? 0.45 : 1)
                        }
                    }
                }
                .flatCard()

                if !favoriteEchos.isEmpty || !recentEchos.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        if !favoriteEchos.isEmpty {
                            savedEchoSection(
                                title: I18n.t(locale, "echo_favorites"),
                                echos: favoriteEchos,
                                showFavoriteMarker: true
                            )
                        }

                        if !recentEchos.isEmpty {
                            savedEchoSection(
                                title: I18n.t(locale, "echo_recent_stories"),
                                echos: recentEchos,
                                showFavoriteMarker: false
                            )
                        }
                    }
                    .flatCard()
                }

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Button {
                            Task { await generate() }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "wand.and.stars")
                                    .font(.system(size: 15, weight: .bold))
                                Text(loading ? I18n.t(locale, "echo_weaving") : I18n.t(locale, "echo_generate"))
                                    .font(.headline.weight(.bold))
                                    .multilineTextAlignment(.center)
                            }
                            .shadow(color: Color.black.opacity(0.18), radius: 0, x: 0, y: 1)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(AppTheme.orange, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(Color.white.opacity(0.65), lineWidth: 1)
                            )
                            .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                        .allowsHitTesting(canGenerate)

                        Button {
                            showCostPopover.toggle()
                        } label: {
                            Image(systemName: "sparkles")
                                .font(.system(size: 17, weight: .semibold))
                                .frame(width: 44, height: 44)
                                .foregroundStyle(AppTheme.textPrimary)
                                .liquidPill(cornerRadius: 12)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(I18n.t(locale, "settings_cost_title"))
                        .echoknotInfoPopover(
                            isPresented: $showCostPopover,
                            title: I18n.t(locale, "settings_cost_title"),
                            text: I18n.t(locale, "settings_cost_body"),
                            emphasis: aiQuotaExceeded ? I18n.t(locale, "settings_cost_quota") : nil
                        )
                    }

                    Text(I18n.t(locale, "echo_min_rule"))
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)

                    Text(I18n.t(locale, "echo_generate_hint"))
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)

                    if let parsedStory {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                if let activeEcho {
                                    Text(UIHelpers.learningLanguageLabel(activeEcho.language, locale: locale))
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(AppTheme.textSecondary)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .liquidPill(cornerRadius: 999)
                                }

                                Spacer()

                                if let activeEcho, canToggleActiveFavorite {
                                    Button {
                                        toggleFavorite(activeEcho.id)
                                    } label: {
                                        Label(
                                            activeEchoIsFavorite ? I18n.t(locale, "echo_unfavorite") : I18n.t(locale, "echo_favorite"),
                                            systemImage: activeEchoIsFavorite ? "star.fill" : "star"
                                        )
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(activeEchoIsFavorite ? AppTheme.orangeStrong : AppTheme.textPrimary)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 7)
                                        .liquidPill(cornerRadius: 999)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            if let favoriteStatusText {
                                Text(favoriteStatusText)
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text(I18n.t(locale, "echo_story_heading").uppercased())
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(AppTheme.textSecondary)
                                StoryContentView(story: parsedStory.source, highlightedWords: storyHighlightTerms, locale: locale)
                            }
                            .flatCard()

                            if !parsedStory.translation.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(I18n.t(locale, "echo_translation_heading").uppercased())
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(AppTheme.textSecondary)
                                    StoryContentView(story: parsedStory.translation, locale: locale)
                                }
                                .flatCard()
                            }
                        }
                    }
                }
                .flatCard()
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .onAppear {
            rebuildCaches()
            if activeEcho == nil {
                activeEcho = recentEchos.first
            }
            refreshStoryHighlightTerms()
        }
        .onChange(of: vocab) { _, _ in
            rebuildCaches()
            refreshStoryHighlightTerms()
        }
        .onChange(of: recentEchos) { _, _ in
            if activeEcho == nil {
                activeEcho = recentEchos.first
            }
            refreshStoryHighlightTerms()
        }
        .onChange(of: activeEcho?.id) { _, _ in
            refreshStoryHighlightTerms()
        }
        .onChange(of: locale) { _, _ in
            refreshStoryHighlightTerms()
        }
    }

    private func toggleSelection(_ id: String) {
        selected = EchoSelectionEngine.toggleSelection(
            id: id,
            selected: selected,
            entriesByID: entriesByID,
            activeLanguage: activeSelectionLanguage,
            hasMixedLanguageSelection: hasMixedLanguageSelection
        )
    }

    private func selectRecent() {
        selected = singleLanguageSelection(
            from: orderedEntries,
            limit: 5,
            preferredLanguage: activeSelectionLanguage ?? targetLanguage
        )
    }

    private func selectYesterday() {
        let now = Date()
        let calendar = Calendar.current
        let startToday = calendar.startOfDay(for: now)
        let startYesterday = calendar.date(byAdding: .day, value: -1, to: startToday) ?? startToday
        let yStart = Int64(startYesterday.timeIntervalSince1970 * 1000)
        let yEnd = Int64(startToday.timeIntervalSince1970 * 1000)
        let candidates = orderedEntries.filter { $0.createdAt >= yStart && $0.createdAt < yEnd }
        selected = singleLanguageSelection(
            from: candidates,
            limit: 5,
            preferredLanguage: activeSelectionLanguage ?? targetLanguage
        )
    }

    private func selectToday() {
        let now = Date()
        let calendar = Calendar.current
        let startToday = calendar.startOfDay(for: now)
        let tStart = Int64(startToday.timeIntervalSince1970 * 1000)
        let tEnd = Int64(now.timeIntervalSince1970 * 1000)
        let candidates = orderedEntries.filter { $0.createdAt >= tStart && $0.createdAt <= tEnd }
        selected = singleLanguageSelection(
            from: candidates,
            limit: 5,
            preferredLanguage: activeSelectionLanguage ?? targetLanguage
        )
    }

    private func selectRandom() {
        let shuffled = orderedEntries.shuffled()
        selected = singleLanguageSelection(
            from: shuffled,
            limit: 5,
            preferredLanguage: activeSelectionLanguage ?? targetLanguage
        )
    }

    private func rebuildCaches() {
        orderedEntries = vocab
        entriesByID = EchoSelectionEngine.entriesByID(vocab)
        selected = selected.intersection(Set(vocab.map(\.id)))
        if orderedEntries.count <= 5 {
            expandedChooseKnots = false
        }
    }

    private func refreshStoryHighlightTerms() {
        guard let activeEcho else {
            storyHighlightTermsCache = selectedTerms
            return
        }

        var terms = Set(
            activeEcho.selectedWords
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        )

        if terms.isEmpty {
            activeEcho.selectedWordIDs.forEach { id in
                guard let entry = entriesByID[id] else { return }
                let token = entry.word.trimmingCharacters(in: .whitespacesAndNewlines)
                if !token.isEmpty {
                    terms.insert(token)
                }
            }
        }

        if terms.isEmpty {
            orderedEntries
                .filter { $0.language == activeEcho.language }
                .forEach { entry in
                    let token = entry.word.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !token.isEmpty else { return }
                    if UIHelpers.containsInflectedMatch(in: activeEcho.sourceStory, term: token) {
                        terms.insert(token)
                    }
                }
        }

        storyHighlightTermsCache = terms.sorted { $0.count > $1.count }
    }

    private func singleLanguageSelection(from candidates: [WordEntry], limit: Int, preferredLanguage: String? = nil) -> Set<String> {
        EchoSelectionEngine.singleLanguageSelection(from: candidates, limit: limit, preferredLanguage: preferredLanguage)
    }

    @ViewBuilder
    private func savedEchoSection(title: String, echos: [EchoStory], showFavoriteMarker: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)

            ForEach(echos) { echo in
                Button {
                    activeEcho = echo
                    favoriteStatusText = nil
                } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(UIHelpers.learningLanguageLabel(echo.language, locale: locale))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.textSecondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .liquidPill(cornerRadius: 999)

                            Text(UIHelpers.formatDate(echo.createdAt, locale: locale))
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)

                            Spacer()

                            if showFavoriteMarker {
                                Image(systemName: "star.fill")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.orangeStrong)
                            }
                        }

                        Text(echo.sourceStory)
                            .font(.footnote)
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(2)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(activeEcho?.id == echo.id ? AppTheme.orange : AppTheme.cardBorder, lineWidth: activeEcho?.id == echo.id ? 1.3 : 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func toggleFavorite(_ echoID: String) {
        let didToggle = onToggleFavoriteEcho(echoID)
        if didToggle {
            favoriteStatusText = nil
            return
        }
        favoriteStatusText = I18n.t(locale, "echo_favorite_limit")
    }

    @MainActor
    private func generate() async {
        guard !loading, !aiQuotaExceeded, selectedWords.count >= 3, !hasMixedLanguageSelection else { return }
        loading = true
        defer { loading = false }

        do {
            let words = Array(selectedWords.prefix(8))
            let language = activeSelectionLanguage ?? targetLanguage
            let generatedStory = try await AIService.generateEchoStory(
                words: words,
                targetLanguage: language,
                learnerLocale: locale,
                proficiencyLevel: proficiencyLevel
            )
            activeEcho = onSaveGeneratedEcho(generatedStory, language, words)
            favoriteStatusText = nil
        } catch {
            let language = activeSelectionLanguage ?? targetLanguage
            if AIService.isQuotaExceededError(error) {
                onQuotaExceeded()
                activeEcho = Self.makePreviewEcho(
                    id: "status-\(UUID().uuidString)",
                    language: language,
                    sourceStory: I18n.t(locale, "echo_story_paused"),
                    englishStory: ""
                )
            } else {
                activeEcho = Self.makePreviewEcho(
                    id: "status-\(UUID().uuidString)",
                    language: language,
                    sourceStory: I18n.t(locale, "echo_story_failed"),
                    englishStory: ""
                )
            }
        }
    }

    private static func makePreviewEcho(
        id: String,
        language: String,
        sourceStory: String,
        englishStory: String,
        selectedWordIDs: [String] = [],
        selectedWords: [String] = []
    ) -> EchoStory {
        EchoStory(
            id: id,
            language: language,
            sourceStory: sourceStory,
            englishStory: englishStory,
            selectedWordIDs: selectedWordIDs,
            selectedWords: selectedWords,
            createdAt: Int64(Date().timeIntervalSince1970 * 1000)
        )
    }

    @ViewBuilder
    private func quickButton(_ label: String, isAnchor: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(isAnchor ? AppTheme.orangeStrong : AppTheme.textPrimary)
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .background(
                    Capsule(style: .continuous)
                        .fill(isAnchor ? AppTheme.orange.opacity(0.18) : Color.white.opacity(0.44))
                )
                .fixedSize(horizontal: true, vertical: false)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func languageBadge(for entry: WordEntry) -> some View {
        Text(UIHelpers.learningLanguageLabel(entry.language, locale: locale))
            .font(.caption2.weight(.semibold))
            .foregroundStyle(AppTheme.textSecondary)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .liquidPill(cornerRadius: 999)
    }
}

private struct FlowButtonLayout<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        WrappingChipLayout(spacing: 8, rowSpacing: 8) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct WrappingChipLayout: Layout {
    let spacing: CGFloat
    let rowSpacing: CGFloat

    init(spacing: CGFloat = 8, rowSpacing: CGFloat = 8) {
        self.spacing = spacing
        self.rowSpacing = rowSpacing
    }

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                usedWidth = max(usedWidth, x - spacing)
                x = 0
                y += rowHeight + rowSpacing
                rowHeight = 0
            }

            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }

        if !subviews.isEmpty {
            usedWidth = max(usedWidth, x - spacing)
            y += rowHeight
        }

        let resolvedWidth = proposal.width ?? usedWidth
        return CGSize(width: resolvedWidth, height: y)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let maxWidth = bounds.width
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.minX + maxWidth {
                x = bounds.minX
                y += rowHeight + rowSpacing
                rowHeight = 0
            }

            subview.place(
                at: CGPoint(x: x, y: y),
                proposal: ProposedViewSize(width: size.width, height: size.height)
            )
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

private struct StoryContentView: View {
    let story: String
    let highlightedWords: [String]
    let locale: AppLocale

    init(story: String, highlightedWords: [String] = [], locale: AppLocale) {
        self.story = story
        self.highlightedWords = highlightedWords
        self.locale = locale
    }

    var body: some View {
        let normalizedTerms = UIHelpers.normalizedHighlightTerms(highlightedWords + UIHelpers.terminologyTerms(for: locale))
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(story.split(separator: "\n", omittingEmptySubsequences: false).enumerated()), id: \.offset) { _, rawLine in
                let line = String(rawLine)
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)

                if trimmed.isEmpty {
                    Spacer().frame(height: 6)
                } else if trimmed.range(of: "^#{1,6}\\s+", options: .regularExpression) != nil {
                    Text(UIHelpers.normalizedMarkdownLine(trimmed))
                        .font(.headline)
                } else if let bullet = trimmed.range(of: "^[-*]\\s+(.+)$", options: .regularExpression) {
                    let content = trimmed[bullet].replacingOccurrences(of: "^[-*]\\s+", with: "", options: .regularExpression)
                    HStack(alignment: .top, spacing: 8) {
                        Text("•")
                            .foregroundStyle(AppTheme.textSecondary)
                        Text(UIHelpers.highlightedString(UIHelpers.normalizedMarkdownLine(content), normalizedTerms: normalizedTerms))
                    }
                } else {
                    Text(UIHelpers.highlightedString(UIHelpers.normalizedMarkdownLine(trimmed), normalizedTerms: normalizedTerms))
                }
            }
        }
    }
}
