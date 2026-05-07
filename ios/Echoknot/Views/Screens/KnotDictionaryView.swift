import SwiftUI

struct KnotDictionaryView: View {
    private enum InputField: Hashable {
        case search
    }

    private enum DateFilter: CaseIterable, Equatable, Sendable {
        case all
        case today
        case last3Days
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

    private var availableSectionIDs: Set<String> { snapshot.availableSectionIDs }

    private var alphabetTokens: [String] { UIHelpers.dictionaryAlphabet + ["#"] }

    private var showsAlphabetIndex: Bool { sectionedEntries.count >= 6 }

    private var contentTrailingInset: CGFloat { showsAlphabetIndex ? 34 : 0 }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    private var isRegularWidth: Bool { horizontalSizeClass == .regular }
    private var navBarBottomPadding: CGFloat { isRegularWidth ? 72 : 112 }

    private var hasSearchText: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var hasActiveWordbookFilters: Bool {
        hasSearchText || selectedDateFilter != .all || selectedPartOfSpeech != nil
    }

    private var selectedDateFilterLabel: String {
        switch selectedDateFilter {
        case .all:
            return I18n.t(locale, "wordbook_filter_all_dates")
        case .today:
            return I18n.t(locale, "wordbook_filter_today")
        case .last3Days:
            return I18n.t(locale, "wordbook_filter_last3")
        }
    }

    private var selectedPartOfSpeechLabel: String {
        guard let selectedPartOfSpeech else {
            return I18n.t(locale, "wordbook_filter_all_pos")
        }
        return UIHelpers.wordPartOfSpeechLabel(selectedPartOfSpeech, locale: locale)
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
            } else {
                ScrollViewReader { proxy in
                    ZStack(alignment: .trailing) {
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 10) {
                                ForEach(sectionedEntries) { section in
                                    sectionView(section, proxy: proxy)
                                        .id(section.id)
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
            selectedPartOfSpeech: selectedPartOfSpeech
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

    // MARK: – Section

    @ViewBuilder
    private func sectionView(_ section: DictionarySection, proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Section header — letter + rule line + count
            HStack(spacing: 10) {
                Text(section.id)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.orangeStrong)
                    .frame(width: 22, alignment: .leading)
                Rectangle()
                    .fill(AppTheme.textSecondary.opacity(0.14))
                    .frame(height: 1)
                Text("\(section.entries.count)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.70))
            }
            .padding(.bottom, 8)
            .padding(.top, 4)

            VStack(spacing: 0) {
                ForEach(Array(section.entries.enumerated()), id: \.element.id) { index, entry in
                    LexiconRow(
                        entry: entry,
                        locale: locale,
                        onSelect: { selectedEntry = $0 },
                        onDelete: onDelete
                    )

                    if index < section.entries.count - 1 {
                        Divider()
                            .padding(.leading, 50)
                            .opacity(0.40)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(AppTheme.cardBackground.opacity(0.92))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(AppTheme.cardBorder, lineWidth: 1)
            )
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
            .padding(.bottom, isRegularWidth ? 56 : 94)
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
    }

    private struct DictionarySnapshot: Sendable {
        var selectedLanguage: String
        var languageOptions: [String]
        var languageCounts: [String: Int]
        var filteredEntries: [WordEntry]
        var sectionedEntries: [DictionarySection]
        var availableSectionIDs: Set<String>
        var partOfSpeechCounts: [WordPartOfSpeech: Int]
        var availablePartOfSpeechOptions: [WordPartOfSpeech]
        var filteredCount: Int

        var isEmpty: Bool {
            languageOptions.isEmpty && filteredEntries.isEmpty && sectionedEntries.isEmpty
        }

        static let empty = DictionarySnapshot(
            selectedLanguage: "",
            languageOptions: [],
            languageCounts: [:],
            filteredEntries: [],
            sectionedEntries: [],
            availableSectionIDs: [],
            partOfSpeechCounts: [:],
            availablePartOfSpeechOptions: [],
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
            let filteredEntries = filteredEntries(
                from: request.vocab,
                selectedLanguage: selectedLanguage,
                searchText: request.searchText,
                selectedDateFilter: request.selectedDateFilter,
                selectedPartOfSpeech: request.selectedPartOfSpeech
            )
            let sectionedEntries = sectionedEntries(from: filteredEntries)

            return DictionarySnapshot(
                selectedLanguage: selectedLanguage,
                languageOptions: languageOptions,
                languageCounts: languageCounts,
                filteredEntries: filteredEntries,
                sectionedEntries: sectionedEntries,
                availableSectionIDs: Set(sectionedEntries.map(\.id)),
                partOfSpeechCounts: partOfSpeechCounts,
                availablePartOfSpeechOptions: availablePartOfSpeechOptions,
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

        private static func filteredEntries(
            from vocab: [WordEntry],
            selectedLanguage: String,
            searchText: String,
            selectedDateFilter: DateFilter,
            selectedPartOfSpeech: WordPartOfSpeech?
        ) -> [WordEntry] {
            let normalizedQuery = UIHelpers.normalizedFirstLetterQuery(searchText)
            let dateRange = selectedDateRangeMs(for: selectedDateFilter)
            return vocab
                .filter { entry in
                    if !selectedLanguage.isEmpty, entry.language != selectedLanguage { return false }
                    if let dateRange, !dateRange.contains(entry.createdAt) { return false }
                    if let selectedPartOfSpeech, entry.effectiveGrammar?.partOfSpeech != selectedPartOfSpeech { return false }
                    return UIHelpers.matchesFirstLetterQuery(
                        normalizedQuery: normalizedQuery,
                        fields: [entry.word, UIHelpers.displayWord(entry), entry.translation, entry.context ?? "", entry.sampleUsage ?? ""]
                    )
                }
                .sorted { lhs, rhs in
                    let lhsKey = UIHelpers.dictionarySortKey(lhs)
                    let rhsKey = UIHelpers.dictionarySortKey(rhs)
                    let wordOrder = lhsKey.localizedCaseInsensitiveCompare(rhsKey)
                    if wordOrder != .orderedSame { return wordOrder == .orderedAscending }
                    let translationOrder = lhs.translation.localizedCaseInsensitiveCompare(rhs.translation)
                    if translationOrder != .orderedSame { return translationOrder == .orderedAscending }
                    return lhs.createdAt > rhs.createdAt
                }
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

// MARK: – Row

private struct LexiconRow: View {
    let entry: WordEntry
    let locale: AppLocale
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
        guard let ctx = entry.context, !ctx.isEmpty else { return nil }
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
