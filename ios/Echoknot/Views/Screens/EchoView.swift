import SwiftUI

struct EchoView: View {
    private static let allLanguageFilterToken = "__all_languages__"

    private enum InputField: Hashable {
        case knotSearch
    }

    let vocab: [WordEntry]
    let aiQuotaExceeded: Bool
    let echoCallsRemaining: Int
    let targetLanguage: String
    let proficiencyLevel: AppProficiencyLevel
    let echoSentenceLimit: Int
    let recentEchos: [EchoStory]
    let favoriteEchos: [EchoStory]
    let locale: AppLocale
    let onQuotaExceeded: () -> Void
    let onConsumeEchoCredit: () -> Void
    let onSaveGeneratedEcho: (String, String, [WordEntry]) -> EchoStory
    let onToggleFavoriteEcho: (String) -> Bool
    let onDeleteEcho: (String) -> Void
    let onDeleteAllEchos: () -> Void

    @State private var activeEcho: EchoStory?
    @State private var loading = false
    @State private var selected: Set<String> = []
    @State private var showCostPopover = false
    @State private var showDailyQuotaAlert = false
    @State private var orderedEntries: [WordEntry] = []
    @State private var entriesByID: [String: WordEntry] = [:]
    @State private var expandedChooseKnots = false
    @State private var favoriteStatusText: String?
    @State private var storyHighlightTermsCache: [String] = []
    @State private var deleteEchoCandidateID: String?
    @State private var showDeleteEchoDialog = false
    @State private var showDeleteAllEchosDialog = false
    @State private var knotLanguageFilter = Self.allLanguageFilterToken
    @State private var knotSearchText = ""
    @State private var savedEchoLanguageFilter = Self.allLanguageFilterToken
    @State private var showTranslation = false
    @FocusState private var focusedField: InputField?

    init(
        vocab: [WordEntry],
        aiQuotaExceeded: Bool,
        echoCallsRemaining: Int = AppSettings.dailyEchoLimit,
        targetLanguage: String,
        proficiencyLevel: AppProficiencyLevel = .beginnerA2,
        echoSentenceLimit: Int = AppSettings.default.echoSentenceLimit,
        recentEchos: [EchoStory] = [],
        favoriteEchos: [EchoStory] = [],
        locale: AppLocale,
        onQuotaExceeded: @escaping () -> Void,
        onConsumeEchoCredit: @escaping () -> Void = {},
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
        onDeleteEcho: @escaping (String) -> Void = { _ in },
        onDeleteAllEchos: @escaping () -> Void = {},
        initialEcho: EchoStory? = nil,
        initialStory: String? = nil,
        initialSelected: Set<String> = []
    ) {
        self.vocab = vocab
        self.aiQuotaExceeded = aiQuotaExceeded
        self.echoCallsRemaining = echoCallsRemaining
        self.targetLanguage = targetLanguage
        self.proficiencyLevel = proficiencyLevel
        self.echoSentenceLimit = max(5, min(10, echoSentenceLimit))
        self.recentEchos = recentEchos
        self.favoriteEchos = favoriteEchos
        self.locale = locale
        self.onQuotaExceeded = onQuotaExceeded
        self.onConsumeEchoCredit = onConsumeEchoCredit
        self.onSaveGeneratedEcho = onSaveGeneratedEcho
        self.onToggleFavoriteEcho = onToggleFavoriteEcho
        self.onDeleteEcho = onDeleteEcho
        self.onDeleteAllEchos = onDeleteAllEchos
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
            return filteredOrderedEntries
        }
        return Array(filteredOrderedEntries.prefix(5))
    }

    private var canToggleChooseKnots: Bool {
        filteredOrderedEntries.count > 5
    }

    private var denseListMode: Bool {
        orderedEntries.count >= 40
    }

    private var canGenerate: Bool {
        !(aiQuotaExceeded || loading || selectedWords.count < 3 || hasMixedLanguageSelection || echoCallsRemaining <= 0)
    }

    private var isDailyQuotaExceeded: Bool { echoCallsRemaining <= 0 }

    private var activeEchoIsFavorite: Bool {
        guard let activeEcho else { return false }
        return favoriteEchos.contains(where: { $0.id == activeEcho.id })
    }

    private var canToggleActiveFavorite: Bool {
        guard let activeEcho else { return false }
        return recentEchos.contains(where: { $0.id == activeEcho.id }) || favoriteEchos.contains(where: { $0.id == activeEcho.id })
    }

    private var availableEchos: [EchoStory] {
        var seen = Set<String>()
        var combined: [EchoStory] = []
        for echo in favoriteEchos + recentEchos {
            guard !seen.contains(echo.id) else { continue }
            seen.insert(echo.id)
            combined.append(echo)
        }
        return combined
    }

    private var knotLanguageCounts: [String: Int] {
        Dictionary(grouping: orderedEntries, by: \.language).mapValues(\.count)
    }

    private var knotLanguageOptions: [String] {
        Array(Set(orderedEntries.map(\.language))).sorted { lhs, rhs in
            UIHelpers.learningLanguageLabel(lhs, locale: locale)
                .localizedStandardCompare(UIHelpers.learningLanguageLabel(rhs, locale: locale)) == .orderedAscending
        }
    }

    private var selectedKnotLanguageFilterLabel: String {
        guard knotLanguageFilter != Self.allLanguageFilterToken else {
            return I18n.t(locale, "echo_filter_all_languages")
        }
        return UIHelpers.learningLanguageLabel(knotLanguageFilter, locale: locale)
    }

    private var filteredOrderedEntries: [WordEntry] {
        let normalizedQuery = UIHelpers.normalizedFirstLetterQuery(knotSearchText)
        return orderedEntries.filter { entry in
            if knotLanguageFilter != Self.allLanguageFilterToken, entry.language != knotLanguageFilter {
                return false
            }
            return UIHelpers.matchesFirstLetterQuery(
                normalizedQuery: normalizedQuery,
                fields: [
                    entry.word,
                    entry.translation,
                    entry.context ?? "",
                    entry.sampleUsage ?? ""
                ]
            )
        }
    }

    private var savedEchoLanguageCounts: [String: Int] {
        Dictionary(grouping: availableEchos, by: \.language).mapValues(\.count)
    }

    private var savedEchoLanguageOptions: [String] {
        Array(Set(availableEchos.map(\.language))).sorted { lhs, rhs in
            UIHelpers.learningLanguageLabel(lhs, locale: locale)
                .localizedStandardCompare(UIHelpers.learningLanguageLabel(rhs, locale: locale)) == .orderedAscending
        }
    }

    private var selectedSavedEchoLanguageFilterLabel: String {
        guard savedEchoLanguageFilter != Self.allLanguageFilterToken else {
            return I18n.t(locale, "echo_filter_all_languages")
        }
        return UIHelpers.learningLanguageLabel(savedEchoLanguageFilter, locale: locale)
    }

    private var filteredFavoriteEchos: [EchoStory] {
        filteredSavedEchos(favoriteEchos)
    }

    private var filteredRecentEchos: [EchoStory] {
        filteredSavedEchos(recentEchos)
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

                if orderedEntries.isEmpty {
                    VStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(AppTheme.orange.opacity(0.08))
                                .frame(width: 72, height: 72)
                            Image(systemName: "wand.and.stars")
                                .font(.system(size: 28, weight: .medium))
                                .foregroundStyle(AppTheme.orange.opacity(0.60))
                        }
                        VStack(spacing: 6) {
                            Text(I18n.t(locale, "echo_empty_vocab_title"))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .multilineTextAlignment(.center)
                            Text(I18n.t(locale, "echo_empty_vocab_body"))
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                                .multilineTextAlignment(.center)
                                .lineLimit(4)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 36)
                    .padding(.horizontal, 12)
                    .flatCard()
                }

                if !orderedEntries.isEmpty { VStack(alignment: .leading, spacing: 10) {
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
                        HStack(spacing: 6) {
                            Text(I18n.t(locale, "echo_selected_count", ["count": selectedWords.count]))
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textSecondary)
                            InfoHintView(label: I18n.t(locale, "echo_quick_select"), text: I18n.t(locale, "hint_quick_select"))
                        }
                    }

                    FlowButtonLayout {
                        quickButton(I18n.t(locale, "echo_recent5"), action: selectRecent)
                        quickButton(I18n.t(locale, "echo_today"), action: selectToday)
                        quickButton(I18n.t(locale, "echo_yesterday"), action: selectYesterday)
                        if !selected.isEmpty {
                            quickButton(I18n.t(locale, "echo_clear"), isAnchor: false, action: clearSelection)
                        }
                    }

                    Divider().opacity(0.35)

                    HStack(spacing: 8) {
                        Menu {
                            Button(I18n.t(locale, "echo_filter_all_languages")) {
                                knotLanguageFilter = Self.allLanguageFilterToken
                            }
                            ForEach(knotLanguageOptions, id: \.self) { language in
                                let label = UIHelpers.learningLanguageLabel(language, locale: locale)
                                let count = knotLanguageCounts[language] ?? 0
                                Button("\(label) (\(count))") {
                                    knotLanguageFilter = language
                                }
                            }
                        } label: {
                            filterPill(
                                title: I18n.t(locale, "echo_filter_language"),
                                selectedValue: selectedKnotLanguageFilterLabel
                            )
                        }
                        .buttonStyle(.plain)

                        if knotLanguageFilter != Self.allLanguageFilterToken || !knotSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Button {
                                knotLanguageFilter = Self.allLanguageFilterToken
                                knotSearchText = ""
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.textSecondary)
                                    .padding(8)
                                    .liquidPill(cornerRadius: 10)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(I18n.t(locale, "dashboard_clear_filters"))
                        }
                    }

                    searchRow(
                        placeholder: I18n.t(locale, "echo_search_knots_placeholder"),
                        text: $knotSearchText
                    )

                    if visibleEntries.isEmpty {
                        Text(I18n.t(locale, "dashboard_no_filtered_results"))
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                            .padding(.vertical, 4)
                    } else {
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
                                                sourceColor: AppTheme.orangeStrong,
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
                                            if checked {
                                                shape.fill(AppTheme.accentBg)
                                            } else if denseListMode {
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
                }
                .flatCard()
                } // end if !orderedEntries.isEmpty

                if !favoriteEchos.isEmpty || !recentEchos.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(I18n.t(locale, "echo_saved_stories"))
                                .font(.headline)
                            Spacer()
                            Menu {
                                Button(I18n.t(locale, "echo_filter_all_languages")) {
                                    savedEchoLanguageFilter = Self.allLanguageFilterToken
                                }
                                ForEach(savedEchoLanguageOptions, id: \.self) { language in
                                    let label = UIHelpers.learningLanguageLabel(language, locale: locale)
                                    let count = savedEchoLanguageCounts[language] ?? 0
                                    Button("\(label) (\(count))") {
                                        savedEchoLanguageFilter = language
                                    }
                                }
                            } label: {
                                compactFilterPill(
                                    systemImage: "globe",
                                    selectedValue: selectedSavedEchoLanguageFilterLabel
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(
                                "\(I18n.t(locale, "echo_filter_language")): \(selectedSavedEchoLanguageFilterLabel)"
                            )
                            Button(role: .destructive) {
                                showDeleteAllEchosDialog = true
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.red)
                                    .padding(9)
                                    .liquidPill(cornerRadius: 999)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(I18n.t(locale, "echo_delete_all"))
                        }

                        if !filteredFavoriteEchos.isEmpty {
                            savedEchoSection(
                                title: I18n.t(locale, "echo_favorites"),
                                echos: filteredFavoriteEchos,
                                showFavoriteMarker: true
                            )
                        }

                        if !filteredRecentEchos.isEmpty {
                            savedEchoSection(
                                title: I18n.t(locale, "echo_recent_stories"),
                                echos: filteredRecentEchos,
                                showFavoriteMarker: false
                            )
                        }

                        if filteredFavoriteEchos.isEmpty, filteredRecentEchos.isEmpty {
                            Text(I18n.t(locale, "echo_saved_no_results"))
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textSecondary)
                                .padding(.vertical, 4)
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
                            .background(AppTheme.orangeStrong, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(Color.white.opacity(0.65), lineWidth: 1)
                            )
                            .foregroundStyle(.white)
                        }
                        .buttonStyle(SpringyButtonStyle(pressScale: 0.96))
                        .disabled(!canGenerate)
                        .opacity(canGenerate ? 1 : 0.52)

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

                    if isDailyQuotaExceeded {
                        Text(I18n.t(locale, "ai_daily_limit_title"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.orangeStrong)
                    } else if echoCallsRemaining <= 2 {
                        Text(I18n.t(locale, "ai_echo_remaining", ["count": echoCallsRemaining]))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.orangeStrong)
                    }

                    if let parsedStory {
                        storyCard(parsedStory: parsedStory)
                    }
                }
                .flatCard()
            }
            .contentShape(Rectangle())
            .onTapGesture {
                focusedField = nil
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear {
            rebuildCaches()
            if activeEcho == nil {
                activeEcho = availableEchos.first
            }
            normalizeSavedEchoLanguageFilter()
            refreshStoryHighlightTerms()
        }
        .onChange(of: vocab) { _, _ in
            rebuildCaches()
            refreshStoryHighlightTerms()
        }
        .onChange(of: recentEchos) { _, _ in
            normalizeSavedEchoLanguageFilter()
            syncActiveEchoWithSavedEchos()
            refreshStoryHighlightTerms()
        }
        .onChange(of: favoriteEchos) { _, _ in
            normalizeSavedEchoLanguageFilter()
            syncActiveEchoWithSavedEchos()
            refreshStoryHighlightTerms()
        }
        .onChange(of: activeEcho?.id) { _, _ in
            showTranslation = false
            refreshStoryHighlightTerms()
        }
        .onChange(of: locale) { _, _ in
            refreshStoryHighlightTerms()
        }
        .confirmationDialog(
            I18n.t(locale, "echo_delete_confirm_title"),
            isPresented: $showDeleteEchoDialog,
            titleVisibility: .visible
        ) {
            Button(I18n.t(locale, "echo_delete"), role: .destructive) {
                guard let id = deleteEchoCandidateID else { return }
                deleteEchoCandidateID = nil
                performDeleteEcho(id: id)
            }
            Button(I18n.t(locale, "modal_close"), role: .cancel) {
                deleteEchoCandidateID = nil
            }
        } message: {
            Text(I18n.t(locale, "echo_delete_confirm_body"))
        }
        .confirmationDialog(
            I18n.t(locale, "echo_delete_all_confirm_title"),
            isPresented: $showDeleteAllEchosDialog,
            titleVisibility: .visible
        ) {
            Button(I18n.t(locale, "echo_delete_all"), role: .destructive) {
                performDeleteAllEchos()
            }
            Button(I18n.t(locale, "modal_close"), role: .cancel) {}
        } message: {
            Text(I18n.t(locale, "echo_delete_all_confirm_body"))
        }
        .alert(I18n.t(locale, "ai_daily_limit_title"), isPresented: $showDailyQuotaAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(I18n.t(locale, "ai_echo_limit_body", ["limit": AppSettings.dailyEchoLimit]))
        }
    }

    // MARK: – Story card with segmented Story / Translation toggle

    @ViewBuilder
    private func storyCard(parsedStory: (source: String, translation: String)) -> some View {
        VStack(alignment: .leading, spacing: 16) {

            // Header: language badge + favourite + delete
            HStack(spacing: 8) {
                if let activeEcho {
                    Text(UIHelpers.learningLanguageLabel(activeEcho.language, locale: locale))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .liquidPill(cornerRadius: 999)
                }

                Spacer()

                if let favoriteStatusText {
                    Text(favoriteStatusText)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .transition(.opacity)
                }

                if let activeEcho, canToggleActiveFavorite {
                    Button {
                        toggleFavorite(activeEcho.id)
                    } label: {
                        Image(systemName: activeEchoIsFavorite ? "star.fill" : "star")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(activeEchoIsFavorite ? AppTheme.orangeStrong : AppTheme.textPrimary)
                            .frame(width: 34, height: 34)
                            .liquidPill(cornerRadius: 10)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(activeEchoIsFavorite ? I18n.t(locale, "echo_unfavorite") : I18n.t(locale, "echo_favorite"))
                }
            }

            // Segmented picker (only shown when translation exists)
            if !parsedStory.translation.isEmpty {
                Picker("", selection: $showTranslation) {
                    Text(I18n.t(locale, "echo_story_tab")).tag(false)
                    Text(I18n.t(locale, "echo_translation_tab")).tag(true)
                }
                .pickerStyle(.segmented)
            }

            // Story content — animated crossfade on tab switch
            Group {
                if showTranslation {
                    StoryContentView(
                        story: parsedStory.translation,
                        locale: locale,
                        style: .translation
                    )
                    .transition(.opacity)
                } else {
                    StoryContentView(
                        story: parsedStory.source,
                        highlightedWords: storyHighlightTerms,
                        locale: locale,
                        style: .source
                    )
                    .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.16), value: showTranslation)
        }
        .flatCard()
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
            from: filteredOrderedEntries,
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
        let candidates = filteredOrderedEntries.filter { $0.createdAt >= yStart && $0.createdAt < yEnd }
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
        let candidates = filteredOrderedEntries.filter { $0.createdAt >= tStart && $0.createdAt <= tEnd }
        selected = singleLanguageSelection(
            from: candidates,
            limit: 5,
            preferredLanguage: activeSelectionLanguage ?? targetLanguage
        )
    }

    private func clearSelection() {
        selected = []
    }

    private func rebuildCaches() {
        orderedEntries = vocab
        entriesByID = EchoSelectionEngine.entriesByID(vocab)
        selected = selected.intersection(Set(vocab.map(\.id)))
        if knotLanguageFilter != Self.allLanguageFilterToken,
           !orderedEntries.contains(where: { $0.language == knotLanguageFilter }) {
            knotLanguageFilter = Self.allLanguageFilterToken
        }
        if orderedEntries.count <= 5 {
            expandedChooseKnots = false
        }
    }

    private func syncActiveEchoWithSavedEchos() {
        if let activeEcho,
           availableEchos.contains(where: { $0.id == activeEcho.id }) {
            return
        }
        self.activeEcho = availableEchos.first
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

    private func filteredSavedEchos(_ echos: [EchoStory]) -> [EchoStory] {
        guard savedEchoLanguageFilter != Self.allLanguageFilterToken else {
            return echos
        }
        return echos.filter { $0.language == savedEchoLanguageFilter }
    }

    private func normalizeSavedEchoLanguageFilter() {
        if savedEchoLanguageFilter != Self.allLanguageFilterToken,
           !availableEchos.contains(where: { $0.language == savedEchoLanguageFilter }) {
            savedEchoLanguageFilter = Self.allLanguageFilterToken
        }
    }

    private func requestDeleteEcho(_ id: String) {
        deleteEchoCandidateID = id
        showDeleteEchoDialog = true
    }

    private func performDeleteEcho(id: String) {
        onDeleteEcho(id)
        if activeEcho?.id == id {
            activeEcho = nil
        }
        favoriteStatusText = nil
    }

    private func performDeleteAllEchos() {
        onDeleteAllEchos()
        activeEcho = nil
        favoriteStatusText = nil
    }

    @ViewBuilder
    private func savedEchoSection(title: String, echos: [EchoStory], showFavoriteMarker: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)

            ForEach(echos) { echo in
                HStack(spacing: 8) {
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

                    Button(role: .destructive) {
                        requestDeleteEcho(echo.id)
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.red)
                            .padding(9)
                            .liquidPill(cornerRadius: 8)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(I18n.t(locale, "echo_delete"))
                }
            }
        }
    }

    @ViewBuilder
    private func filterPill(title: String, selectedValue: String) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
            Text(selectedValue)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .liquidPill(cornerRadius: 10)
    }

    @ViewBuilder
    private func compactFilterPill(systemImage: String, selectedValue: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
            Text(selectedValue)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .liquidPill(cornerRadius: 10)
    }

    @ViewBuilder
    private func searchRow(placeholder: String, text: Binding<String>) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
            TextField(placeholder, text: text)
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
                .font(.footnote)
                .focused($focusedField, equals: .knotSearch)

            if !text.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button {
                    text.wrappedValue = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .liquidPill(cornerRadius: 10)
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
        guard !isDailyQuotaExceeded else {
            showDailyQuotaAlert = true
            return
        }
        loading = true
        defer { loading = false }

        do {
            let words = Array(selectedWords.prefix(8))
            let language = activeSelectionLanguage ?? targetLanguage
            let generatedStory = try await AIService.generateEchoStory(
                words: words,
                targetLanguage: language,
                learnerLocale: locale,
                proficiencyLevel: proficiencyLevel,
                sentenceLimit: echoSentenceLimit
            )
            activeEcho = onSaveGeneratedEcho(generatedStory, language, words)
            favoriteStatusText = nil
            onConsumeEchoCredit()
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
    enum Style {
        case source
        case translation

        var bodyFont: Font {
            switch self {
            case .source:
                return .system(.body, design: .serif)
            case .translation:
                return .system(.body, design: .default)
            }
        }

        var headingFont: Font {
            switch self {
            case .source:
                return .system(.headline, design: .serif)
            case .translation:
                return .system(.headline, design: .default)
            }
        }

        var isItalic: Bool {
            switch self {
            case .source:
                return false
            case .translation:
                return true
            }
        }
    }

    let story: String
    let highlightedWords: [String]
    let locale: AppLocale
    let style: Style

    init(story: String, highlightedWords: [String] = [], locale: AppLocale, style: Style = .source) {
        self.story = story
        self.highlightedWords = highlightedWords
        self.locale = locale
        self.style = style
    }

    var body: some View {
        let normalizedTerms = UIHelpers.normalizedHighlightTerms(highlightedWords + UIHelpers.terminologyTerms(for: locale))
        VStack(alignment: .leading, spacing: 11) {
            ForEach(Array(story.split(separator: "\n", omittingEmptySubsequences: false).enumerated()), id: \.offset) { _, rawLine in
                let line = String(rawLine)
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)

                if trimmed.isEmpty {
                    Spacer().frame(height: 6)
                } else if trimmed.range(of: "^#{1,6}\\s+", options: .regularExpression) != nil {
                    Text(UIHelpers.normalizedMarkdownLine(trimmed))
                        .font(style.headingFont)
                        .storyStyleItalic(style.isItalic)
                } else if let bullet = trimmed.range(of: "^[-*]\\s+(.+)$", options: .regularExpression) {
                    let content = trimmed[bullet].replacingOccurrences(of: "^[-*]\\s+", with: "", options: .regularExpression)
                    HStack(alignment: .top, spacing: 8) {
                        Text("•")
                            .foregroundStyle(AppTheme.textSecondary)
                            .font(style.bodyFont)
                        Text(
                            UIHelpers.highlightedString(
                                UIHelpers.normalizedMarkdownLine(content),
                                normalizedTerms: normalizedTerms,
                                useHighlightFont: !style.isItalic
                            )
                        )
                            .font(style.bodyFont)
                            .storyStyleItalic(style.isItalic)
                    }
                } else {
                    Text(
                        UIHelpers.highlightedString(
                            UIHelpers.normalizedMarkdownLine(trimmed),
                            normalizedTerms: normalizedTerms,
                            useHighlightFont: !style.isItalic
                        )
                    )
                        .font(style.bodyFont)
                        .storyStyleItalic(style.isItalic)
                }
            }
        }
    }
}

private extension View {
    @ViewBuilder
    func storyStyleItalic(_ enabled: Bool) -> some View {
        if enabled {
            self.italic()
        } else {
            self
        }
    }
}
