import SwiftUI

struct KnotDictionaryView: View {
    private enum InputField: Hashable {
        case search
    }

    private enum DateFilter: CaseIterable, Equatable, Sendable {
        case all
        case today
        case last3Days
        case lastWeek
        case lastMonth
    }

    private enum LibraryMode: String, CaseIterable, Equatable, Sendable {
        case explore
        case search
        case all
    }

    let vocab: [WordEntry]
    let locale: AppLocale
    let onDelete: (String) -> Void
    var preferredLanguage: String? = nil
    var onNormalizeWords: (() -> Void)? = nil
    var onRefreshWordBook: (() async throws -> Int)? = nil
    var onAdd: (() -> Void)? = nil
    var onEdit: ((String, WordDraft) -> Void)? = nil
    var onRefreshDetails: ((String) async throws -> WordEntry)? = nil

    @State private var searchText = ""
    @State private var selectedEntry: WordEntry?
    @State private var selectedLanguage: String
    @State private var snapshot = DictionarySnapshot.empty
    @State private var snapshotTask: Task<Void, Never>?
    @State private var isPreparingSnapshot = false
    @State private var highlightedSectionID: String?
    @State private var isRefreshingWordBook = false
    @State private var refreshWordBookErrorMessage: String?
    @State private var showNormalizeConfirm = false
    @State private var showRefreshWordBookConfirm = false
    @State private var selectedDateFilter: DateFilter = .all
    @State private var selectedPartOfSpeech: WordPartOfSpeech?
    @State private var selectedSectionFilter: String?
    @State private var selectedMode: LibraryMode = .explore
    @FocusState private var focusedField: InputField?

    init(
        vocab: [WordEntry],
        locale: AppLocale,
        onDelete: @escaping (String) -> Void,
        preferredLanguage: String? = nil,
        onNormalizeWords: (() -> Void)? = nil,
        onRefreshWordBook: (() async throws -> Int)? = nil,
        onAdd: (() -> Void)? = nil,
        onEdit: ((String, WordDraft) -> Void)? = nil,
        onRefreshDetails: ((String) async throws -> WordEntry)? = nil
    ) {
        self.vocab = vocab
        self.locale = locale
        self.onDelete = onDelete
        self.preferredLanguage = preferredLanguage
        self.onNormalizeWords = onNormalizeWords
        self.onRefreshWordBook = onRefreshWordBook
        self.onAdd = onAdd
        self.onEdit = onEdit
        self.onRefreshDetails = onRefreshDetails
        _selectedLanguage = State(initialValue: preferredLanguage ?? "")
    }

    private var languageOptions: [String] {
        snapshot.languageOptions
    }

    private var languageCounts: [String: Int] {
        snapshot.languageCounts
    }

    private var filteredEntries: [WordEntry] {
        snapshot.filteredEntries
    }

    private var sectionedEntries: [DictionarySection] {
        snapshot.sectionedEntries
    }

    private var listItems: [DictionaryListItem] {
        snapshot.listItems
    }

    private var availableSectionIDs: Set<String> { snapshot.availableSectionIDs }

    private var alphabetTokens: [String] { UIHelpers.dictionaryAlphabet + ["#"] }

    private var effectiveMode: LibraryMode {
        if hasSearchText { return .search }
        if hasActiveWordbookFilters, selectedMode == .explore { return .all }
        return selectedMode
    }

    private var showsAlphabetIndex: Bool {
        effectiveMode == .all && sectionedEntries.count >= 6
    }

    private var contentTrailingInset: CGFloat { showsAlphabetIndex ? 34 : 0 }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    private var isRegularWidth: Bool { horizontalSizeClass == .regular }
    private var navBarBottomPadding: CGFloat { isRegularWidth ? 68 : 100 }

    private var hasSearchText: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var hasActiveWordbookFilters: Bool {
        hasSearchText || selectedDateFilter != .all || selectedPartOfSpeech != nil || selectedSectionFilter != nil
    }

    private var selectedDateFilterLabel: String {
        switch selectedDateFilter {
        case .all:
            return I18n.t(locale, "wordbook_filter_all_dates")
        case .today:
            return I18n.t(locale, "wordbook_filter_today")
        case .last3Days:
            return I18n.t(locale, "wordbook_filter_last3")
        case .lastWeek:
            return I18n.t(locale, "wordbook_filter_last_week")
        case .lastMonth:
            return I18n.t(locale, "wordbook_filter_last_month")
        }
    }

    private var selectedPartOfSpeechLabel: String {
        guard let selectedPartOfSpeech else {
            return I18n.t(locale, "wordbook_filter_all_pos")
        }
        return UIHelpers.wordPartOfSpeechLabel(selectedPartOfSpeech, locale: locale)
    }

    private var selectedSectionFilterLabel: String {
        selectedSectionFilter ?? I18n.t(locale, "wordbook_filter_all_letters")
    }

    private var partOfSpeechCounts: [WordPartOfSpeech: Int] {
        snapshot.partOfSpeechCounts
    }

    private var availablePartOfSpeechOptions: [WordPartOfSpeech] {
        snapshot.availablePartOfSpeechOptions
    }

    private var statsLine: String {
        let count = snapshot.filteredCount
        if languageOptions.count <= 1 || !selectedLanguage.isEmpty {
            return I18n.t(locale, "lexicon_stats", ["count": count])
        }
        let langs = snapshot.languageOptions
            .prefix(3)
            .map { UIHelpers.learningLanguageLabel($0, locale: locale) }
            .joined(separator: " · ")
        return I18n.t(locale, "lexicon_stats_languages", ["count": count, "languages": langs])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerArea
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 12)

            if languageOptions.count > 1 {
                languageTabsStrip
                    .padding(.bottom, 10)
            }

            searchBarRow
                .padding(.horizontal, 16)
                .padding(.bottom, 10)

            modePicker
                .padding(.horizontal, 16)
                .padding(.bottom, 10)

            filterControlsRow
                .padding(.horizontal, 16)
                .padding(.bottom, 12)

            if isPreparingSnapshot && snapshot.isEmpty && !vocab.isEmpty {
                ProgressView()
                    .tint(AppTheme.orange)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.bottom, navBarBottomPadding)
            } else if sectionedEntries.isEmpty {
                DictionaryEmptyState(locale: locale, hasSearchText: hasSearchText)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.bottom, navBarBottomPadding)
            } else if effectiveMode == .explore {
                exploreContent
            } else {
                dictionaryListContent
            }
        }
        .sheet(item: $selectedEntry) { entry in
            KnotDetailSheet(
                entry: entry,
                locale: locale,
                onDelete: onDelete,
                onEdit: onEdit,
                onRefreshDetails: onRefreshDetails
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .confirmationDialog(
            I18n.t(locale, "dictionary_normalize_confirm_title"),
            isPresented: $showNormalizeConfirm,
            titleVisibility: .visible
        ) {
            Button(I18n.t(locale, "dictionary_normalize_confirm_button"), role: .destructive) {
                onNormalizeWords?()
            }
            Button(I18n.t(locale, "modal_close"), role: .cancel) {}
        } message: {
            Text(I18n.t(locale, "dictionary_normalize_confirm_body"))
        }
        .confirmationDialog(
            I18n.t(locale, "refresh_ai_usage_confirm_title"),
            isPresented: $showRefreshWordBookConfirm,
            titleVisibility: .visible
        ) {
            Button(I18n.t(locale, "refresh_ai_usage_confirm_button")) {
                Task { await refreshWordBook() }
            }
            Button(I18n.t(locale, "modal_close"), role: .cancel) {}
        } message: {
            Text(I18n.t(locale, "refresh_ai_usage_confirm_body"))
        }
        .alert(
            I18n.t(locale, "dictionary_refresh_failed_title"),
            isPresented: Binding(
                get: { refreshWordBookErrorMessage != nil },
                set: { if !$0 { refreshWordBookErrorMessage = nil } }
            )
        ) {
            Button(I18n.t(locale, "modal_close"), role: .cancel) {}
        } message: {
            Text(refreshWordBookErrorMessage ?? "")
        }
        .onAppear {
            scheduleSnapshotRebuild()
        }
        .onDisappear {
            highlightedSectionID = nil
        }
        .onChange(of: vocab) { _, _ in
            scheduleSnapshotRebuild()
        }
        .onChange(of: locale) { _, _ in
            scheduleSnapshotRebuild()
        }
        .onChange(of: preferredLanguage) { _, _ in
            scheduleSnapshotRebuild()
        }
        .onChange(of: selectedLanguage) { _, _ in
            scheduleSnapshotRebuild()
        }
        .onChange(of: searchText) { _, _ in
            scheduleSnapshotRebuild()
        }
        .onChange(of: selectedDateFilter) { _, _ in
            scheduleSnapshotRebuild()
        }
        .onChange(of: selectedPartOfSpeech) { _, _ in
            scheduleSnapshotRebuild()
        }
        .onChange(of: selectedSectionFilter) { _, _ in
            scheduleSnapshotRebuild()
        }
    }

    // MARK: – Header

    private var headerArea: some View {
        AppScreenHeader(
            title: I18n.t(locale, "dictionary_title"),
            subtitle: statsLine
        ) {
            headerActions
        }
    }

    @ViewBuilder
    private var headerActions: some View {
        HStack(spacing: 8) {
            if onNormalizeWords != nil {
                Button {
                    showNormalizeConfirm = true
                } label: {
                    Image(systemName: "textformat.size.smaller")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .frame(width: 34, height: 34)
                        .liquidPill(cornerRadius: 10)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(I18n.t(locale, "dictionary_normalize_action"))
            }

            if onRefreshWordBook != nil {
                Button {
                    showRefreshWordBookConfirm = true
                } label: {
                    ZStack {
                        Color.clear.frame(width: 34, height: 34)
                        if isRefreshingWordBook {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .tint(AppTheme.orange)
                                .scaleEffect(0.72)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                        }
                    }
                    .frame(width: 34, height: 34)
                    .liquidPill(cornerRadius: 10)
                }
                .buttonStyle(.plain)
                .disabled(isRefreshingWordBook)
                .accessibilityLabel(I18n.t(locale, "dictionary_refresh_action"))
            }

            if let onAdd {
                Button(action: onAdd) {
                    Label(I18n.t(locale, "dictionary_add_action"), systemImage: "plus")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.onAccent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(AppTheme.orangeStrong, in: Capsule(style: .continuous))
                        .overlay(
                            Capsule(style: .continuous).stroke(AppTheme.glassStrokeInner, lineWidth: 1)
                        )
                }
                .buttonStyle(SpringyButtonStyle(pressScale: 0.94))
            }
        }
    }

    // MARK: – Language tab strip

    private var languageTabsStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(languageOptions, id: \.self) { language in
                    languageTab(
                        title: UIHelpers.learningLanguageLabel(language, locale: locale),
                        count: languageCounts[language] ?? 0,
                        isSelected: selectedLanguage == language
                    ) {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.spring(response: 0.22, dampingFraction: 0.78)) {
                            selectedLanguage = language
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func languageTab(title: String, count: Int, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .font(.subheadline.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? AppTheme.onAccent : AppTheme.textPrimary)
                Text("\(count)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(isSelected ? AppTheme.onAccent.opacity(0.72) : AppTheme.textSecondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        Capsule(style: .continuous)
                            .fill(isSelected ? AppTheme.glassStrokeSoft : AppTheme.cardBackground.opacity(0.82))
                    )
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background {
                Capsule(style: .continuous)
                    .fill(isSelected ? AppTheme.orangeStrong : AppTheme.cardBackground.opacity(0.92))
            }
            .overlay(
                Capsule(style: .continuous)
                    .stroke(isSelected ? AppTheme.glassStrokeInner : AppTheme.cardBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: – Library modes

    private var modePicker: some View {
        HStack(spacing: 6) {
            ForEach(LibraryMode.allCases, id: \.self) { mode in
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.82)) {
                        selectedMode = mode
                    }
                    if mode == .search {
                        focusedField = .search
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: modeIcon(mode))
                            .font(.caption2.weight(.bold))
                        Text(modeTitle(mode))
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(effectiveMode == mode ? AppTheme.onAccent : AppTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        Capsule(style: .continuous)
                            .fill(effectiveMode == mode ? AppTheme.orangeStrong : AppTheme.cardBackground.opacity(0.92))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(effectiveMode == mode ? AppTheme.glassStrokeInner : AppTheme.cardBorder, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func modeTitle(_ mode: LibraryMode) -> String {
        switch mode {
        case .explore:
            return I18n.t(locale, "wordbook_mode_explore")
        case .search:
            return I18n.t(locale, "wordbook_mode_search")
        case .all:
            return I18n.t(locale, "wordbook_mode_all")
        }
    }

    private func modeIcon(_ mode: LibraryMode) -> String {
        switch mode {
        case .explore:
            return "square.grid.2x2.fill"
        case .search:
            return "magnifyingglass"
        case .all:
            return "text.justify"
        }
    }

    // MARK: – Search bar

    private var searchBarRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)

            TextField(I18n.t(locale, "dictionary_search_placeholder"), text: $searchText)
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
                .font(.subheadline)
                .focused($focusedField, equals: .search)

            if hasSearchText {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .buttonStyle(.plain)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.14), value: hasSearchText)
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AppTheme.cardBackground.opacity(0.94))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(AppTheme.cardBorder, lineWidth: 1)
        )
    }

    // MARK: – Filters

    private var filterControlsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Menu {
                    Button(I18n.t(locale, "wordbook_filter_all_dates")) {
                        selectedDateFilter = .all
                    }
                    Button(I18n.t(locale, "wordbook_filter_today")) {
                        selectedDateFilter = .today
                    }
                    Button(I18n.t(locale, "wordbook_filter_last3")) {
                        selectedDateFilter = .last3Days
                    }
                    Button(I18n.t(locale, "wordbook_filter_last_week")) {
                        selectedDateFilter = .lastWeek
                    }
                    Button(I18n.t(locale, "wordbook_filter_last_month")) {
                        selectedDateFilter = .lastMonth
                    }
                } label: {
                    filterChip(
                        title: I18n.t(locale, "wordbook_filter_date"),
                        selectedValue: selectedDateFilterLabel,
                        isActive: selectedDateFilter != .all
                    )
                }
                .buttonStyle(.plain)

                Menu {
                    Button(I18n.t(locale, "wordbook_filter_all_pos")) {
                        selectedPartOfSpeech = nil
                    }
                    ForEach(availablePartOfSpeechOptions, id: \.self) { pos in
                        Button("\(UIHelpers.wordPartOfSpeechLabel(pos, locale: locale)) (\(partOfSpeechCounts[pos] ?? 0))") {
                            selectedPartOfSpeech = pos
                        }
                    }
                } label: {
                    filterChip(
                        title: I18n.t(locale, "wordbook_filter_pos"),
                        selectedValue: selectedPartOfSpeechLabel,
                        isActive: selectedPartOfSpeech != nil
                    )
                }
                .buttonStyle(.plain)

                Menu {
                    Button(I18n.t(locale, "wordbook_filter_all_letters")) {
                        selectedSectionFilter = nil
                    }
                    ForEach(Array(snapshot.sectionCounts.keys).sorted { lhs, rhs in
                        switch (lhs, rhs) {
                        case ("#", "#"): return false
                        case ("#", _):   return false
                        case (_, "#"):   return true
                        default:         return lhs < rhs
                        }
                    }, id: \.self) { sectionID in
                        Button("\(sectionID) (\(snapshot.sectionCounts[sectionID] ?? 0))") {
                            selectedSectionFilter = sectionID
                        }
                    }
                } label: {
                    filterChip(
                        title: I18n.t(locale, "wordbook_filter_letter"),
                        selectedValue: selectedSectionFilterLabel,
                        isActive: selectedSectionFilter != nil
                    )
                }
                .buttonStyle(.plain)

                if hasActiveWordbookFilters {
                    Button {
                        clearWordbookFilters()
                    } label: {
                        Label(I18n.t(locale, "wordbook_clear_filters"), systemImage: "xmark")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .liquidPill(cornerRadius: 10)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func filterChip(title: String, selectedValue: String, isActive: Bool) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isActive ? AppTheme.onAccent.opacity(0.78) : AppTheme.textSecondary)
            Text(selectedValue)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isActive ? AppTheme.onAccent : AppTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(isActive ? AppTheme.onAccent.opacity(0.72) : AppTheme.textSecondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            Capsule(style: .continuous)
                .fill(isActive ? AppTheme.orangeStrong : AppTheme.cardBackground.opacity(0.92))
        )
        .overlay(
            Capsule(style: .continuous)
                .stroke(isActive ? AppTheme.glassStrokeInner : AppTheme.cardBorder, lineWidth: 1)
        )
    }

    private func clearWordbookFilters() {
        searchText = ""
        selectedDateFilter = .all
        selectedPartOfSpeech = nil
        selectedSectionFilter = nil
    }

    private func scheduleSnapshotRebuild() {
        snapshotTask?.cancel()
        isPreparingSnapshot = true

        let request = DictionarySnapshotRequest(
            vocab: vocab,
            locale: locale,
            preferredLanguage: preferredLanguage,
            selectedLanguage: selectedLanguage,
            searchText: searchText,
            selectedDateFilter: selectedDateFilter,
            selectedPartOfSpeech: selectedPartOfSpeech,
            selectedSectionFilter: selectedSectionFilter
        )

        snapshotTask = Task {
            let next = await Task.detached(priority: .userInitiated) {
                DictionarySnapshot.build(from: request)
            }.value

            guard !Task.isCancelled else { return }
            snapshot = next
            isPreparingSnapshot = false

            if selectedLanguage != next.selectedLanguage {
                selectedLanguage = next.selectedLanguage
            }
        }
    }

    // MARK: – Content modes

    private var dictionaryListContent: some View {
        ScrollViewReader { proxy in
            ZStack(alignment: .trailing) {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(listItems) { item in
                            switch item {
                            case let .sectionHeader(section):
                                sectionHeaderView(section)
                                    .id(section.id)
                            case let .entry(entry):
                                dictionaryRow(entry, showsContext: effectiveMode == .search)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.trailing, contentTrailingInset)
                    .padding(.bottom, navBarBottomPadding)
                }
                .scrollDismissesKeyboard(.interactively)

                if showsAlphabetIndex {
                    alphabetIndex(proxy: proxy)
                }
            }
        }
    }

    private var exploreContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                if !snapshot.recentEntries.isEmpty {
                    exploreShelf(
                        title: I18n.t(locale, "wordbook_explore_recent"),
                        subtitle: I18n.t(locale, "wordbook_explore_recent_caption"),
                        entries: snapshot.recentEntries,
                        systemImage: "clock.fill"
                    )
                }

                if !snapshot.needsReviewEntries.isEmpty {
                    exploreShelf(
                        title: I18n.t(locale, "wordbook_explore_review"),
                        subtitle: I18n.t(locale, "wordbook_explore_review_caption"),
                        entries: snapshot.needsReviewEntries,
                        systemImage: "lightbulb.max.fill"
                    )
                }

                if !snapshot.availablePartOfSpeechOptions.isEmpty {
                    grammarShelf
                }

                alphabetJumpGrid
            }
            .padding(.horizontal, 16)
            .padding(.bottom, navBarBottomPadding)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func sectionHeaderView(_ section: DictionarySectionHeader) -> some View {
        HStack(spacing: 10) {
            Text(section.id)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.orangeStrong)
                .frame(width: 22, alignment: .leading)
            Rectangle()
                .fill(AppTheme.textSecondary.opacity(0.14))
                .frame(height: 1)
            Text("\(section.count)")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary.opacity(0.70))
        }
        .padding(.top, 7)
        .padding(.bottom, 2)
    }

    private func dictionaryRow(_ entry: WordEntry, showsContext: Bool) -> some View {
        LexiconRow(
            entry: entry,
            locale: locale,
            showsContext: showsContext,
            onSelect: { selectedEntry = $0 },
            onDelete: onDelete
        )
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AppTheme.cardBackground.opacity(0.92))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(AppTheme.cardBorder, lineWidth: 1)
        )
    }

    private func exploreShelf(title: String, subtitle: String, entries: [WordEntry], systemImage: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            exploreSectionTitle(title: title, subtitle: subtitle, systemImage: systemImage)

            VStack(spacing: 8) {
                ForEach(entries) { entry in
                    dictionaryRow(entry, showsContext: true)
                }
            }
        }
    }

    private func exploreSectionTitle(title: String, subtitle: String, systemImage: String) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: systemImage)
                .font(.caption.weight(.bold))
                .foregroundStyle(AppTheme.orangeStrong)
                .frame(width: 26, height: 26)
                .background(
                    Circle()
                        .fill(AppTheme.orange.opacity(0.12))
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
    }

    private var grammarShelf: some View {
        VStack(alignment: .leading, spacing: 10) {
            exploreSectionTitle(
                title: I18n.t(locale, "wordbook_explore_grammar"),
                subtitle: I18n.t(locale, "wordbook_explore_grammar_caption"),
                systemImage: "tag.fill"
            )

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 8)], spacing: 8) {
                ForEach(snapshot.availablePartOfSpeechOptions, id: \.self) { pos in
                    Button {
                        selectedPartOfSpeech = pos
                        selectedMode = .all
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(UIHelpers.wordPartOfSpeechLabel(pos, locale: locale))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.78)
                            Text(I18n.t(locale, "wordbook_count_short", ["count": snapshot.partOfSpeechCounts[pos] ?? 0]))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(AppTheme.cardBackground.opacity(0.92))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(AppTheme.cardBorder, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var alphabetJumpGrid: some View {
        VStack(alignment: .leading, spacing: 10) {
            exploreSectionTitle(
                title: I18n.t(locale, "wordbook_explore_alphabet"),
                subtitle: I18n.t(locale, "wordbook_explore_alphabet_caption"),
                systemImage: "textformat"
            )

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(alphabetTokens, id: \.self) { letter in
                    let count = snapshot.sectionCounts[letter] ?? 0
                    Button {
                        guard count > 0 else { return }
                        selectedSectionFilter = letter
                        selectedMode = .all
                    } label: {
                        VStack(spacing: 1) {
                            Text(letter)
                                .font(.caption.weight(.bold))
                            Text("\(count)")
                                .font(.system(size: 9, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(count > 0 ? AppTheme.textPrimary : AppTheme.textSecondary.opacity(0.35))
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(count > 0 ? AppTheme.cardBackground.opacity(0.92) : AppTheme.cardBackground.opacity(0.42))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(AppTheme.cardBorder.opacity(count > 0 ? 1 : 0.45), lineWidth: 1)
                        )
                    }
                    .disabled(count == 0)
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: – Alphabet scrubber

    private func alphabetIndex(proxy: ScrollViewProxy) -> some View {
        let railHeight = min(max(CGFloat(alphabetTokens.count) * 11.5, 250), 332)

        return VStack {
            Spacer(minLength: 0)

            ZStack(alignment: .trailing) {
                if let highlightedSectionID {
                    alphabetSelectionBadge(highlightedSectionID)
                        .offset(x: -44)
                        .transition(.scale(scale: 0.92).combined(with: .opacity))
                }

                GeometryReader { railProxy in
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        VStack(spacing: 0) {
                            ForEach(alphabetTokens, id: \.self) { letter in
                                alphabetIndexLabel(letter)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                            }
                        }
                        .frame(width: 20)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .fill(AppTheme.cardBackground.opacity(0.96))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .stroke(AppTheme.cardBorder, lineWidth: 1)
                        )
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .highPriorityGesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                handleAlphabetInteraction(at: value.location, railSize: railProxy.size, proxy: proxy)
                            }
                            .onEnded { _ in highlightedSectionID = nil }
                    )
                }
                .frame(width: 44, height: railHeight)
            }
            .padding(.trailing, 2)
            .padding(.bottom, isRegularWidth ? 52 : 82)
            .animation(.easeInOut(duration: 0.14), value: highlightedSectionID)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
        .zIndex(2)
    }

    private func alphabetIndexLabel(_ letter: String) -> some View {
        let available = availableSectionIDs.contains(letter)
        let isHighlighted = highlightedSectionID == letter

        return ZStack {
            if isHighlighted, available {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(AppTheme.orange)
                    .padding(.horizontal, 2)
                    .padding(.vertical, 1)
            }
            Text(letter)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(
                    isHighlighted && available
                        ? AppTheme.onAccent
                        : (available ? AppTheme.orangeStrong : AppTheme.textSecondary.opacity(0.35))
                )
                .minimumScaleFactor(0.7)
        }
    }

    private func alphabetSelectionBadge(_ letter: String) -> some View {
        Text(letter)
            .font(.system(size: 16, weight: .bold, design: .rounded))
            .foregroundStyle(AppTheme.onAccent)
            .frame(width: 38, height: 38)
            .background(AppTheme.orangeStrong, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .shadow(color: AppTheme.orangeStrong.opacity(0.20), radius: 8, x: 0, y: 3)
    }

    private func handleAlphabetInteraction(at location: CGPoint, railSize: CGSize, proxy: ScrollViewProxy) {
        guard railSize.height > 0 else { return }
        let verticalInset: CGFloat = 8
        let usableHeight = max(railSize.height - (verticalInset * 2), 1)
        let progress = min(max((location.y - verticalInset) / usableHeight, 0), 0.999)
        let rawIndex = Int(progress * CGFloat(alphabetTokens.count))
        let targetLetter = alphabetTokens[min(max(rawIndex, 0), alphabetTokens.count - 1)]
        guard let resolvedSectionID = resolvedSectionID(for: targetLetter) else { return }
        guard highlightedSectionID != resolvedSectionID else { return }
        highlightedSectionID = resolvedSectionID
        focusedField = nil
        withAnimation(.easeOut(duration: 0.14)) {
            proxy.scrollTo(resolvedSectionID, anchor: .top)
        }
    }

    private func resolvedSectionID(for targetLetter: String) -> String? {
        if availableSectionIDs.contains(targetLetter) { return targetLetter }
        guard let targetIndex = alphabetTokens.firstIndex(of: targetLetter) else { return nil }
        let available = alphabetTokens.filter { availableSectionIDs.contains($0) }
        guard !available.isEmpty else { return nil }
        return available.min { lhs, rhs in
            guard let lhsIndex = alphabetTokens.firstIndex(of: lhs),
                  let rhsIndex = alphabetTokens.firstIndex(of: rhs) else { return false }
            return abs(lhsIndex - targetIndex) < abs(rhsIndex - targetIndex)
        }
    }

    private func refreshWordBook() async {
        guard let onRefreshWordBook, !isRefreshingWordBook else { return }
        isRefreshingWordBook = true
        defer { isRefreshingWordBook = false }
        do {
            _ = try await onRefreshWordBook()
        } catch {
            refreshWordBookErrorMessage = error.localizedDescription
        }
    }
}

// MARK: – Data helpers

private extension KnotDictionaryView {
    private struct DictionarySnapshotRequest: Sendable {
        let vocab: [WordEntry]
        let locale: AppLocale
        let preferredLanguage: String?
        let selectedLanguage: String
        let searchText: String
        let selectedDateFilter: DateFilter
        let selectedPartOfSpeech: WordPartOfSpeech?
        let selectedSectionFilter: String?
    }

    private struct DictionarySnapshot: Sendable {
        var selectedLanguage: String
        var languageOptions: [String]
        var languageCounts: [String: Int]
        var filteredEntries: [WordEntry]
        var sectionedEntries: [DictionarySection]
        var listItems: [DictionaryListItem]
        var availableSectionIDs: Set<String>
        var sectionCounts: [String: Int]
        var partOfSpeechCounts: [WordPartOfSpeech: Int]
        var availablePartOfSpeechOptions: [WordPartOfSpeech]
        var recentEntries: [WordEntry]
        var needsReviewEntries: [WordEntry]
        var filteredCount: Int

        var isEmpty: Bool {
            languageOptions.isEmpty && filteredEntries.isEmpty && sectionedEntries.isEmpty && recentEntries.isEmpty
        }

        static let empty = DictionarySnapshot(
            selectedLanguage: "",
            languageOptions: [],
            languageCounts: [:],
            filteredEntries: [],
            sectionedEntries: [],
            listItems: [],
            availableSectionIDs: [],
            sectionCounts: [:],
            partOfSpeechCounts: [:],
            availablePartOfSpeechOptions: [],
            recentEntries: [],
            needsReviewEntries: [],
            filteredCount: 0
        )

        static func build(from request: DictionarySnapshotRequest) -> DictionarySnapshot {
            let languageOptions = languageOptions(
                from: request.vocab,
                locale: request.locale
            )
            let selectedLanguage = resolvedSelectedLanguage(
                current: request.selectedLanguage,
                preferredLanguage: request.preferredLanguage,
                languageOptions: languageOptions
            )
            let languageCounts = Dictionary(grouping: request.vocab, by: \.language).mapValues(\.count)
            let partOfSpeechCounts = partOfSpeechCounts(
                from: request.vocab,
                selectedLanguage: selectedLanguage
            )
            let availablePartOfSpeechOptions = WordPartOfSpeech.allCases.filter { (partOfSpeechCounts[$0] ?? 0) > 0 }
            let baseEntries = baseEntries(from: request.vocab, selectedLanguage: selectedLanguage)
            let allSections = sectionedEntries(from: alphaSortedEntries(baseEntries))
            let sectionCounts = Dictionary(uniqueKeysWithValues: allSections.map { ($0.id, $0.entries.count) })
            let filteredEntries = filteredEntries(
                from: request.vocab,
                selectedLanguage: selectedLanguage,
                searchText: request.searchText,
                selectedDateFilter: request.selectedDateFilter,
                selectedPartOfSpeech: request.selectedPartOfSpeech,
                selectedSectionFilter: request.selectedSectionFilter
            )
            let sectionedEntries = sectionedEntries(from: filteredEntries)
            let listItems = listItems(from: sectionedEntries)

            return DictionarySnapshot(
                selectedLanguage: selectedLanguage,
                languageOptions: languageOptions,
                languageCounts: languageCounts,
                filteredEntries: filteredEntries,
                sectionedEntries: sectionedEntries,
                listItems: listItems,
                availableSectionIDs: Set(sectionedEntries.map(\.id)),
                sectionCounts: sectionCounts,
                partOfSpeechCounts: partOfSpeechCounts,
                availablePartOfSpeechOptions: availablePartOfSpeechOptions,
                recentEntries: Array(baseEntries.sorted { $0.createdAt > $1.createdAt }.prefix(5)),
                needsReviewEntries: Array(needsReviewEntries(from: baseEntries).prefix(5)),
                filteredCount: filteredEntries.count
            )
        }

        private static func languageOptions(from vocab: [WordEntry], locale: AppLocale) -> [String] {
            Array(Set(vocab.map(\.language))).sorted { lhs, rhs in
                UIHelpers.learningLanguageLabel(lhs, locale: locale)
                    .localizedCaseInsensitiveCompare(UIHelpers.learningLanguageLabel(rhs, locale: locale)) == .orderedAscending
            }
        }

        private static func resolvedSelectedLanguage(
            current: String,
            preferredLanguage: String?,
            languageOptions: [String]
        ) -> String {
            if languageOptions.isEmpty { return "" }
            if languageOptions.contains(current) { return current }
            if let preferredLanguage, languageOptions.contains(preferredLanguage) {
                return preferredLanguage
            }
            return languageOptions.first ?? ""
        }

        private static func partOfSpeechCounts(
            from vocab: [WordEntry],
            selectedLanguage: String
        ) -> [WordPartOfSpeech: Int] {
            var counts: [WordPartOfSpeech: Int] = [:]
            for entry in vocab {
                if !selectedLanguage.isEmpty, entry.language != selectedLanguage { continue }
                guard let pos = entry.effectiveGrammar?.partOfSpeech else { continue }
                counts[pos, default: 0] += 1
            }
            return counts
        }

        private static func baseEntries(from vocab: [WordEntry], selectedLanguage: String) -> [WordEntry] {
            vocab.filter { entry in
                selectedLanguage.isEmpty || entry.language == selectedLanguage
            }
        }

        private static func alphaSortedEntries(_ entries: [WordEntry]) -> [WordEntry] {
            entries.sorted { lhs, rhs in
                let lhsKey = UIHelpers.dictionarySortKey(lhs)
                let rhsKey = UIHelpers.dictionarySortKey(rhs)
                let wordOrder = lhsKey.localizedCaseInsensitiveCompare(rhsKey)
                if wordOrder != .orderedSame { return wordOrder == .orderedAscending }
                let translationOrder = lhs.translation.localizedCaseInsensitiveCompare(rhs.translation)
                if translationOrder != .orderedSame { return translationOrder == .orderedAscending }
                return lhs.createdAt > rhs.createdAt
            }
        }

        private static func filteredEntries(
            from vocab: [WordEntry],
            selectedLanguage: String,
            searchText: String,
            selectedDateFilter: DateFilter,
            selectedPartOfSpeech: WordPartOfSpeech?,
            selectedSectionFilter: String?
        ) -> [WordEntry] {
            let normalizedQuery = UIHelpers.normalizedFirstLetterQuery(searchText)
            let dateRange = selectedDateRangeMs(for: selectedDateFilter)
            return alphaSortedEntries(vocab
                .filter { entry in
                    if !selectedLanguage.isEmpty, entry.language != selectedLanguage { return false }
                    if let dateRange, !dateRange.contains(entry.createdAt) { return false }
                    if let selectedPartOfSpeech, entry.effectiveGrammar?.partOfSpeech != selectedPartOfSpeech { return false }
                    if let selectedSectionFilter,
                       UIHelpers.dictionarySectionTitle(for: UIHelpers.dictionarySortKey(entry)) != selectedSectionFilter {
                        return false
                    }
                    return UIHelpers.matchesFirstLetterQuery(
                        normalizedQuery: normalizedQuery,
                        fields: [entry.word, UIHelpers.displayWord(entry), entry.translation, entry.context ?? "", entry.sampleUsage ?? ""]
                    )
                })
        }

        private static func sectionedEntries(from filteredEntries: [WordEntry]) -> [DictionarySection] {
            let grouped = Dictionary(grouping: filteredEntries) { entry in
                UIHelpers.dictionarySectionTitle(for: UIHelpers.dictionarySortKey(entry))
            }
            return grouped.keys.sorted { lhs, rhs in
                switch (lhs, rhs) {
                case ("#", "#"): return false
                case ("#", _):   return false
                case (_, "#"):   return true
                default:         return lhs < rhs
                }
            }
            .map { key in DictionarySection(id: key, entries: grouped[key] ?? []) }
        }

        private static func listItems(from sections: [DictionarySection]) -> [DictionaryListItem] {
            sections.flatMap { section -> [DictionaryListItem] in
                [.sectionHeader(DictionarySectionHeader(id: section.id, count: section.entries.count))]
                    + section.entries.map(DictionaryListItem.entry)
            }
        }

        private static func needsReviewEntries(from entries: [WordEntry]) -> [WordEntry] {
            entries
                .filter { entry in
                    let hasExample = !(entry.sampleUsage ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || !(entry.aiExpansion?.exampleSentence ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    return !hasExample || entry.effectiveGrammar?.hasContent != true
                }
                .sorted { $0.createdAt < $1.createdAt }
        }

        private static func selectedDateRangeMs(for filter: DateFilter) -> Range<Int64>? {
            let calendar = Calendar.current
            let todayStart = calendar.startOfDay(for: Date())
            let start: Date

            switch filter {
            case .all:
                return nil
            case .today:
                start = todayStart
            case .last3Days:
                start = calendar.date(byAdding: .day, value: -2, to: todayStart) ?? todayStart.addingTimeInterval(-172_800)
            case .lastWeek:
                start = calendar.date(byAdding: .day, value: -6, to: todayStart) ?? todayStart.addingTimeInterval(-518_400)
            case .lastMonth:
                start = calendar.date(byAdding: .day, value: -29, to: todayStart) ?? todayStart.addingTimeInterval(-2_505_600)
            }

            let end = calendar.date(byAdding: .day, value: 1, to: todayStart) ?? todayStart.addingTimeInterval(86_400)
            return Int64(start.timeIntervalSince1970 * 1000) ..< Int64(end.timeIntervalSince1970 * 1000)
        }
    }

}

// MARK: – Section model

private struct DictionarySection: Identifiable, Sendable {
    let id: String
    let entries: [WordEntry]
}

private struct DictionarySectionHeader: Identifiable, Sendable {
    let id: String
    let count: Int
}

private enum DictionaryListItem: Identifiable, Sendable {
    case sectionHeader(DictionarySectionHeader)
    case entry(WordEntry)

    var id: String {
        switch self {
        case let .sectionHeader(section):
            return "section-\(section.id)"
        case let .entry(entry):
            return "entry-\(entry.id)"
        }
    }
}

// MARK: – Row

private struct LexiconRow: View {
    let entry: WordEntry
    let locale: AppLocale
    var showsContext: Bool = true
    let onSelect: (WordEntry) -> Void
    let onDelete: (String) -> Void

    @Environment(\.colorScheme) private var colorScheme

    private var pos: WordPartOfSpeech? {
        entry.grammar?.partOfSpeech ?? entry.aiExpansion?.grammar?.partOfSpeech
    }

    private var articlePrefix: String {
        let art = entry.grammar?.article ?? entry.aiExpansion?.grammar?.article ?? ""
        return art.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var wordDisplayPrefix: String? {
        let art = articlePrefix
        if !art.isEmpty { return art }
        return UIHelpers.reflexivePronoun(entry)
    }

    private var posLabel: String? {
        guard let pos else { return nil }
        return UIHelpers.wordPartOfSpeechLabel(pos, locale: locale)
    }

    private var contextSnippet: String? {
        guard showsContext, let ctx = entry.context, !ctx.isEmpty else { return nil }
        let trimmed = ctx.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.count > 40 {
            return String(trimmed.prefix(40)) + "…"
        }
        return trimmed
    }

    var body: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            onSelect(entry)
        } label: {
            HStack(alignment: .center, spacing: 0) {
                // POS accent bar
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(AppTheme.posColor(for: pos))
                    .frame(width: 3)
                    .padding(.vertical, 10)
                    .padding(.trailing, 12)
                    .padding(.leading, 14)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        // article / reflexive prefix + word
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            if let prefix = wordDisplayPrefix {
                                Text(prefix)
                                    .font(.subheadline.weight(.regular))
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            Text(UIHelpers.bareWordDisplay(entry))
                                .font(.headline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)
                        }

                        if let label = posLabel {
                            Text(label)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(AppTheme.posColor(for: pos))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(AppTheme.posColor(for: pos).opacity(0.12))
                                )
                                .lineLimit(1)
                        }
                    }

                    Text(UIHelpers.dictionaryDisplayTranslation(entry))
                        .font(.subheadline.italic())
                        .foregroundStyle(AppTheme.textPrimary.opacity(0.78))
                        .lineLimit(1)

                    if let ctx = contextSnippet {
                        HStack(spacing: 4) {
                            Image(systemName: "mappin.and.ellipse")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(AppTheme.textSecondary.opacity(0.65))
                            Text(ctx)
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                                .lineLimit(1)
                        }
                        .padding(.top, 1)
                    }
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.45))
                    .padding(.trailing, 14)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(SpringyButtonStyle(pressScale: 0.99))
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
                onDelete(entry.id)
            } label: {
                Label(I18n.t(locale, "delete"), systemImage: "trash")
            }
        }
        .contextMenu {
            Button {
                onSelect(entry)
            } label: {
                Label(I18n.t(locale, "view_details"), systemImage: "eye")
            }
            Button(role: .destructive) {
                onDelete(entry.id)
            } label: {
                Label(I18n.t(locale, "delete"), systemImage: "trash")
            }
        }
    }
}

// MARK: – Empty state

private struct DictionaryEmptyState: View {
    let locale: AppLocale
    let hasSearchText: Bool

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(AppTheme.orange.opacity(0.08))
                    .frame(width: 72, height: 72)
                Image(systemName: hasSearchText ? "magnifyingglass" : "character.book.closed")
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(AppTheme.orangeStrong.opacity(0.80))
            }

            VStack(spacing: 6) {
                Text(hasSearchText ? I18n.t(locale, "dictionary_empty_filtered") : I18n.t(locale, "dictionary_empty"))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.textPrimary)
                    .multilineTextAlignment(.center)

                if !hasSearchText {
                    Text(I18n.t(locale, "dictionary_subtitle"))
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .padding(.horizontal, 32)
    }
}
