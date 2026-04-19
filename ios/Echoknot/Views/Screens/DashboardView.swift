import SwiftUI
import UIKit

struct DashboardView: View {
    enum GroupBy: String {
        case date
        case anchor
        case language
    }

    private enum InputField: Hashable {
        case knotSearch
    }

    private static let allLanguageFilterToken = "__all_languages__"

    let vocab: [WordEntry]
    let showRecentPreview: Bool
    var recentKnotsLimit: Int = 1
    var allKnotsCollapsedLimit: Int = 5
    let locale: AppLocale
    let streakCount: Int
    let hasStreakToday: Bool
    let onDelete: (String) -> Void
    let onExportKnots: (AppController.ExportFormat) -> URL?
    var onEdit: ((String, WordDraft) -> Void)? = nil
    var onRefreshDetails: ((String) async throws -> WordEntry)? = nil

    @State private var groupBy: GroupBy = .date
    @State private var showStreakInfo = false
    @State private var groupedRows: [(String, [WordEntry])] = []
    @State private var selectedEntry: WordEntry?
    @State private var deleteCandidateID: String?
    @State private var showDeleteDialog = false
    @State private var exportShareItem: DashboardExportShareItem?
    @State private var showExportError = false
    @State private var isAllKnotsExpanded = false
    @State private var selectedLanguageFilter = Self.allLanguageFilterToken
    @State private var selectedDateFilterStartMs: Int64?
    @State private var selectedTagFilter = ""
    @State private var knotSearchText = ""
    @State private var groupRecomputeTask: Task<Void, Never>?
    @FocusState private var focusedField: InputField?
    private var denseListMode: Bool { vocab.count >= 40 }
    private var effectiveRecentKnotsLimit: Int { max(1, min(5, recentKnotsLimit)) }
    private var effectiveAllKnotsCollapsedLimit: Int { max(5, min(30, allKnotsCollapsedLimit)) }
    private var filteredKnotCount: Int { groupedRows.reduce(0) { $0 + $1.1.count } }
    private var canExpandAllKnots: Bool { filteredKnotCount > effectiveAllKnotsCollapsedLimit }
    private var hiddenAllKnotsCount: Int { max(filteredKnotCount - effectiveAllKnotsCollapsedLimit, 0) }

    private var languageCounts: [String: Int] {
        Dictionary(grouping: vocab, by: \.language).mapValues(\.count)
    }

    private var availableLanguages: [String] {
        Array(Set(vocab.map(\.language)))
            .sorted { lhs, rhs in
                UIHelpers.learningLanguageLabel(lhs, locale: locale)
                    .localizedStandardCompare(UIHelpers.learningLanguageLabel(rhs, locale: locale)) == .orderedAscending
            }
    }

    private var availableTags: [String] {
        let allTags = vocab.flatMap(\.tags)
        return Array(Set(allTags)).sorted()
    }

    private var dateCountsByStartMs: [Int64: Int] {
        var counts: [Int64: Int] = [:]
        for entry in vocab {
            let dayStart = startOfDayMs(for: entry.createdAt)
            counts[dayStart, default: 0] += 1
        }
        return counts
    }

    private var availableDateStartValues: [Int64] {
        dateCountsByStartMs.keys.sorted(by: >)
    }

    private var selectedLanguageFilterLabel: String {
        guard selectedLanguageFilter != Self.allLanguageFilterToken else {
            return I18n.t(locale, "dashboard_filter_all_languages")
        }
        return UIHelpers.learningLanguageLabel(selectedLanguageFilter, locale: locale)
    }

    private var selectedDateFilterLabel: String {
        guard let selectedDateFilterStartMs else {
            return I18n.t(locale, "dashboard_filter_all_dates")
        }
        return UIHelpers.formatDate(selectedDateFilterStartMs, locale: locale)
    }

    private var selectedTagFilterLabel: String {
        selectedTagFilter.isEmpty
            ? I18n.t(locale, "dashboard_filter_all_tags")
            : selectedTagFilter
    }

    private var hasActiveAllKnotsFilters: Bool {
        selectedLanguageFilter != Self.allLanguageFilterToken
            || selectedDateFilterStartMs != nil
            || !knotSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !selectedTagFilter.isEmpty
    }

    private var filteredVocab: [WordEntry] {
        let dateRange = selectedDateRangeMs
        let normalizedQuery = UIHelpers.normalizedFirstLetterQuery(knotSearchText)
        let trimmedTag = selectedTagFilter.trimmingCharacters(in: .whitespacesAndNewlines)

        return vocab.filter { entry in
            if selectedLanguageFilter != Self.allLanguageFilterToken, entry.language != selectedLanguageFilter {
                return false
            }

            if let dateRange {
                let createdAt = entry.createdAt
                if createdAt < dateRange.lowerBound || createdAt >= dateRange.upperBound {
                    return false
                }
            }

            if !trimmedTag.isEmpty, !entry.tags.contains(trimmedTag) {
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

    private var selectedDateRangeMs: Range<Int64>? {
        guard let selectedDateFilterStartMs else { return nil }
        let startDate = Date(timeIntervalSince1970: TimeInterval(selectedDateFilterStartMs) / 1000)
        let endDate = Calendar.current.date(byAdding: .day, value: 1, to: startDate) ?? startDate.addingTimeInterval(86_400)
        let endMs = Int64(endDate.timeIntervalSince1970 * 1000)
        return selectedDateFilterStartMs ..< endMs
    }

    private var visibleGroupedRows: [(String, [WordEntry])] {
        guard !isAllKnotsExpanded else { return groupedRows }
        var remaining = effectiveAllKnotsCollapsedLimit
        var result: [(String, [WordEntry])] = []

        for (group, entries) in groupedRows where remaining > 0 {
            let slice = Array(entries.prefix(remaining))
            guard !slice.isEmpty else { continue }
            result.append((group, slice))
            remaining -= slice.count
        }

        return result
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(I18n.t(locale, "header_home_title"))
                                .font(AppTheme.pageHeaderFont)
                                .tracking(0.4)
                            Text(I18n.t(locale, "header_home_subtitle", ["count": vocab.count]))
                                .font(AppTheme.pageSubtitleFont)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        Spacer(minLength: 8)
                        streakBadge
                    }
                }

                if vocab.isEmpty {
                    dashboardEmptyState
                } else {
                    knotOfDayCard
                    if showRecentPreview {
                        recentSection
                    }
                    allKnotsSection
                }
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
        .sheet(item: $selectedEntry) { entry in
            KnotDetailSheet(
                entry: entry,
                locale: locale,
                onDelete: onDelete,
                onEdit: onEdit,
                onRefreshDetails: onRefreshDetails
            )
        }
        .sheet(item: $exportShareItem) { item in
            DashboardShareSheet(activityItems: [item.url])
        }
        .confirmationDialog(I18n.t(locale, "confirm_delete"), isPresented: $showDeleteDialog, titleVisibility: .visible) {
            Button(I18n.t(locale, "delete"), role: .destructive) {
                if let id = deleteCandidateID {
                    onDelete(id)
                }
                deleteCandidateID = nil
            }
            Button(I18n.t(locale, "modal_close"), role: .cancel) {
                deleteCandidateID = nil
            }
        }
        .alert(
            I18n.t(locale, "settings_export_failed_title"),
            isPresented: $showExportError
        ) {
            Button(I18n.t(locale, "modal_close"), role: .cancel) {}
        } message: {
            Text(I18n.t(locale, "settings_export_failed_body"))
        }
        .onAppear {
            if groupedRows.isEmpty, groupBy == .date, availableLanguages.count >= 3 {
                groupBy = .language
            }
            recomputeGroupsImmediately()
        }
        .onChange(of: groupBy) { _, _ in recomputeGroupsImmediately() }
        .onChange(of: vocab) { _, _ in recomputeGroupsImmediately() }
        .onChange(of: locale) { _, _ in recomputeGroupsImmediately() }
        .onChange(of: selectedLanguageFilter) { _, _ in recomputeGroupsImmediately() }
        .onChange(of: selectedDateFilterStartMs) { _, _ in recomputeGroupsImmediately() }
        .onChange(of: selectedTagFilter) { _, _ in recomputeGroupsImmediately() }
        .onChange(of: knotSearchText) { _, _ in scheduleSearchRecompute() }
        .onDisappear {
            groupRecomputeTask?.cancel()
            groupRecomputeTask = nil
        }
    }

    // MARK: – Streak badge

    @ViewBuilder
    private var streakBadge: some View {
        Button {
            showStreakInfo = true
        } label: {
            if streakCount > 0 || hasStreakToday {
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 5) {
                        Text("🔥")
                            .font(.system(size: 16))
                        Text(
                            streakCount > 0
                                ? I18n.t(locale, "streak_label", ["count": streakCount])
                                : ""
                        )
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.orangeStrong)
                    }
                    Text(
                        hasStreakToday
                            ? I18n.t(locale, "streak_today_done")
                            : I18n.t(locale, "streak_today_goal")
                    )
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .liquidPill(cornerRadius: 12)
            } else {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("🌱")
                        .font(.system(size: 16))
                    Text(I18n.t(locale, "streak_start"))
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .liquidPill(cornerRadius: 12)
            }
        }
        .buttonStyle(SpringyButtonStyle(pressScale: 0.94))
        .popover(isPresented: $showStreakInfo) {
            VStack(alignment: .leading, spacing: 10) {
                Text(I18n.t(locale, "streak_info_title"))
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text(I18n.t(locale, "streak_info_body"))
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: 260)
            .presentationCompactAdaptation(.popover)
        }
    }

    // MARK: – Knot of the Day

    @ViewBuilder
    private var knotOfDayCard: some View {
        if let knot = knotOfDay {
            Button {
                selectedEntry = knot
            } label: {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Text(I18n.t(locale, "knot_of_day_title").uppercased())
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(AppTheme.orange.opacity(0.80))
                            Spacer(minLength: 0)
                            Text(UIHelpers.learningLanguageLabel(knot.language, locale: locale))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(AppTheme.textSecondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(.ultraThinMaterial, in: Capsule(style: .continuous))
                        }

                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(knot.word)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(AppTheme.orange)
                                .lineLimit(1)
                            Text(knot.translation)
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textPrimary.opacity(0.82))
                                .lineLimit(1)
                        }

                        if let sample = knot.sampleUsage, !sample.isEmpty {
                            Text(UIHelpers.highlightedSampleSentence(sample, knot: knot.word))
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                                .lineLimit(2)
                        }
                    }

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary.opacity(0.50))
                }
            }
            .buttonStyle(SpringyButtonStyle(pressScale: 0.98))
            .flatCard()
        }
    }

    private var knotOfDay: WordEntry? {
        guard !vocab.isEmpty else { return nil }
        let calendar = Calendar.current
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: Date()) ?? 1
        let index = dayOfYear % vocab.count
        return vocab[index]
    }

    // MARK: – Empty state

    private var dashboardEmptyState: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(AppTheme.orange.opacity(0.08))
                    .frame(width: 80, height: 80)
                Image(systemName: "character.book.closed")
                    .font(.system(size: 32, weight: .medium))
                    .foregroundStyle(AppTheme.orange.opacity(0.60))
            }
            VStack(spacing: 6) {
                Text(I18n.t(locale, "empty_knots"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .multilineTextAlignment(.center)
                Text(I18n.t(locale, "walkthrough_body_1"))
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .padding(.horizontal, 12)
        .flatCard()
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(I18n.t(locale, "recent_knots"))
                    .font(.headline)
                Spacer()
                HStack(spacing: 6) {
                    Text(I18n.t(locale, "preview_mode"))
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                    InfoHintView(label: I18n.t(locale, "recent_knots"), text: I18n.t(locale, "hint_recent_knots"))
                }
            }
            .padding(.bottom, 6)

            ForEach(Array(vocab.prefix(effectiveRecentKnotsLimit).enumerated()), id: \.element.id) { index, entry in
                recentKnotRow(for: entry)
                if index < min(effectiveRecentKnotsLimit, vocab.count) - 1 {
                    Divider().opacity(0.45)
                }
            }
        }
        .flatCard()
    }

    /// Flat row for the recent-knots section (no inner sub-card, divider-separated)
    @ViewBuilder
    private func recentKnotRow(for entry: WordEntry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                KnotLinkedPairView(
                    source: entry.word,
                    target: entry.translation,
                    sourceFont: .body.weight(.semibold),
                    targetFont: .body,
                    sourceColor: AppTheme.orange,
                    targetColor: AppTheme.textPrimary,
                    lineLimit: 1,
                    symbolSize: 13,
                    useLiquidGlassConnector: !denseListMode
                )
                Spacer(minLength: 4)
                languageBadge(for: entry)
            }
            if let usage = entry.sampleUsage, !usage.isEmpty {
                Text(UIHelpers.highlightedSampleSentence(usage, knot: entry.word))
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(2)
            }
            if !entry.tags.isEmpty {
                knotTagRow(for: entry)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onTapGesture {
            selectedEntry = entry
        }
    }

    private var allKnotsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Text(I18n.t(locale, "all_knots"))
                        .font(.headline)
                    if canExpandAllKnots {
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                isAllKnotsExpanded.toggle()
                            }
                        } label: {
                            Image(systemName: isAllKnotsExpanded ? "chevron.up" : "chevron.down")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.textSecondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 5)
                                .liquidPill(cornerRadius: 8)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(
                            I18n.t(locale, isAllKnotsExpanded ? "dashboard_collapse_all_knots" : "dashboard_expand_all_knots")
                        )
                    }
                }
                Spacer()
                Menu {
                    Button {
                        exportKnots(.json)
                    } label: {
                        Label(I18n.t(locale, "settings_export_json_button"), systemImage: "doc.text")
                    }
                    Button {
                        exportKnots(.pdf)
                    } label: {
                        Label(I18n.t(locale, "settings_export_pdf_button"), systemImage: "doc.richtext")
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .padding(8)
                        .liquidPill(cornerRadius: 10)
                }
                .disabled(vocab.isEmpty)
                InfoHintView(label: I18n.t(locale, "all_knots"), text: I18n.t(locale, "hint_all_knots"))
            }

            Picker("", selection: $groupBy) {
                Text(I18n.t(locale, "by_date")).tag(GroupBy.date)
                Text(I18n.t(locale, "by_anchor")).tag(GroupBy.anchor)
                Text(I18n.t(locale, "dashboard_group_by_language")).tag(GroupBy.language)
            }
            .pickerStyle(.segmented)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Menu {
                        Button(I18n.t(locale, "dashboard_filter_all_languages")) {
                            selectedLanguageFilter = Self.allLanguageFilterToken
                        }
                        ForEach(availableLanguages, id: \.self) { language in
                            let label = UIHelpers.learningLanguageLabel(language, locale: locale)
                            let count = languageCounts[language] ?? 0
                            Button("\(label) (\(count))") {
                                selectedLanguageFilter = language
                            }
                        }
                    } label: {
                        filterPill(
                            title: I18n.t(locale, "dashboard_filter_language"),
                            selectedValue: selectedLanguageFilterLabel
                        )
                    }
                    .buttonStyle(.plain)

                    Menu {
                        Button(I18n.t(locale, "dashboard_filter_all_dates")) {
                            selectedDateFilterStartMs = nil
                        }
                        ForEach(availableDateStartValues, id: \.self) { dateStart in
                            let dateLabel = UIHelpers.formatDate(dateStart, locale: locale)
                            let count = dateCountsByStartMs[dateStart] ?? 0
                            Button("\(dateLabel) (\(count))") {
                                selectedDateFilterStartMs = dateStart
                            }
                        }
                    } label: {
                        filterPill(
                            title: I18n.t(locale, "dashboard_filter_date"),
                            selectedValue: selectedDateFilterLabel
                        )
                    }
                    .buttonStyle(.plain)

                    if !availableTags.isEmpty {
                        Menu {
                            Button(I18n.t(locale, "dashboard_filter_all_tags")) {
                                selectedTagFilter = ""
                            }
                            ForEach(availableTags, id: \.self) { tag in
                                Button(tag) {
                                    selectedTagFilter = tag
                                }
                            }
                        } label: {
                            filterPill(
                                title: I18n.t(locale, "dashboard_filter_tag"),
                                selectedValue: selectedTagFilterLabel
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    if hasActiveAllKnotsFilters {
                        Button {
                            clearAllKnotsFilters()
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
            }

            searchRow(
                placeholder: I18n.t(locale, "dashboard_search_placeholder"),
                text: $knotSearchText
            )

            if hasActiveAllKnotsFilters {
                Text(
                    I18n.t(
                        locale,
                        "dashboard_showing_filtered",
                        ["shown": filteredKnotCount, "total": vocab.count]
                    )
                )
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
            }

            if visibleGroupedRows.isEmpty {
                Text(I18n.t(locale, "dashboard_no_filtered_results"))
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(.vertical, 6)
            } else {
                LazyVStack(alignment: .leading, spacing: 18) {
                    ForEach(visibleGroupedRows, id: \.0) { group, entries in
                        groupSection(group: group, entries: entries)
                    }
                }
            }
        }
        .flatCard()
    }

    private func groupSection(group: String, entries: [WordEntry]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Rule-line header — visually anchors each date/anchor/language group
            HStack(spacing: 10) {
                Text(group.uppercased())
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.orange.opacity(0.85))
                    .fixedSize()
                Rectangle()
                    .fill(AppTheme.textSecondary.opacity(0.18))
                    .frame(height: 1)
            }
            .padding(.bottom, 10)

            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                flatKnotRow(for: entry)
                if index < entries.count - 1 {
                    Divider().opacity(0.45)
                }
            }
        }
    }

    /// Flat knot row — no inner sub-card, just clean typography + dividers.
    @ViewBuilder
    private func flatKnotRow(for entry: WordEntry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            KnotLinkedPairView(
                source: entry.word,
                target: entry.translation,
                sourceFont: .body.weight(.semibold),
                targetFont: .body,
                sourceColor: AppTheme.orange,
                targetColor: AppTheme.textPrimary,
                lineLimit: 1,
                symbolSize: 13,
                useLiquidGlassConnector: !denseListMode
            )
            HStack(spacing: 5) {
                languageBadge(for: entry)
                if let ctx = entry.context, !ctx.isEmpty {
                    Text("·")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                    Text(ctx)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                Spacer(minLength: 0)
                Text(UIHelpers.formatTime(entry.createdAt, locale: locale))
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            if !entry.tags.isEmpty {
                knotTagRow(for: entry)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onTapGesture {
            selectedEntry = entry
        }
        .contextMenu {
            if onEdit != nil {
                Button {
                    selectedEntry = entry
                } label: {
                    Label(I18n.t(locale, "edit_knot"), systemImage: "pencil")
                }
            }
            Button(role: .destructive) {
                deleteCandidateID = entry.id
                showDeleteDialog = true
            } label: {
                Label(I18n.t(locale, "delete"), systemImage: "trash")
            }
        }
    }

    private func recomputeGroups() {
        var map: [String: [WordEntry]] = [:]
        var order: [String] = []
        let noAnchorLabel = I18n.t(locale, "no_memory_anchor")

        for entry in filteredVocab {
            let rawAnchor = UIHelpers.getAnchor(entry)
            let key: String
            switch groupBy {
            case .date:
                key = UIHelpers.formatDate(entry.createdAt, locale: locale)
            case .anchor:
                key = rawAnchor == "No anchor" ? noAnchorLabel : rawAnchor
            case .language:
                key = UIHelpers.learningLanguageLabel(entry.language, locale: locale)
            }

            if map[key] == nil { order.append(key) }
            map[key, default: []].append(entry)
        }

        if groupBy == .language {
            order.sort { $0.localizedStandardCompare($1) == .orderedAscending }
        }

        groupedRows = order.map { ($0, map[$0] ?? []) }
    }

    private func recomputeGroupsImmediately() {
        groupRecomputeTask?.cancel()
        groupRecomputeTask = nil
        recomputeGroups()
    }

    private func scheduleSearchRecompute() {
        groupRecomputeTask?.cancel()
        groupRecomputeTask = Task {
            try? await Task.sleep(nanoseconds: 140_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                recomputeGroups()
                groupRecomputeTask = nil
            }
        }
    }

    private func exportKnots(_ format: AppController.ExportFormat) {
        guard let fileURL = onExportKnots(format) else {
            showExportError = true
            return
        }
        exportShareItem = DashboardExportShareItem(url: fileURL)
    }

    private func clearAllKnotsFilters() {
        selectedLanguageFilter = Self.allLanguageFilterToken
        selectedDateFilterStartMs = nil
        selectedTagFilter = ""
        knotSearchText = ""
    }

    private func startOfDayMs(for timestamp: Int64) -> Int64 {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000)
        let startOfDay = Calendar.current.startOfDay(for: date)
        return Int64(startOfDay.timeIntervalSince1970 * 1000)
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

    @ViewBuilder
    private func languageBadge(for entry: WordEntry) -> some View {
        Text(UIHelpers.learningLanguageLabel(entry.language, locale: locale))
            .font(.caption2.weight(.semibold))
            .foregroundStyle(AppTheme.textSecondary)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Group {
                    let shape = Capsule(style: .continuous)
                    if denseListMode {
                        shape.fill(Color.white.opacity(0.48))
                    } else {
                        shape.fill(.ultraThinMaterial)
                    }
                }
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(denseListMode ? Color.white.opacity(0.38) : Color.white.opacity(0.55), lineWidth: 1)
            )
    }

    /// Horizontal scrolling row of small tag pills shown inside a knot row
    @ViewBuilder
    private func knotTagRow(for entry: WordEntry) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 5) {
                ForEach(entry.tags, id: \.self) { tag in
                    Text(tag)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppTheme.orangeStrong.opacity(0.85))
                        .lineLimit(1)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(AppTheme.orange.opacity(0.12), in: Capsule(style: .continuous))
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(AppTheme.orange.opacity(0.28), lineWidth: 1)
                        )
                }
            }
        }
        .padding(.top, 1)
    }
}

private struct DashboardExportShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

private struct DashboardShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
