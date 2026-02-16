import SwiftUI

struct EchoView: View {
    let vocab: [WordEntry]
    let aiQuotaExceeded: Bool
    let targetLanguage: String
    let locale: AppLocale
    let onQuotaExceeded: () -> Void

    @State private var story: String?
    @State private var loading = false
    @State private var selected: Set<String> = []
    @State private var showCostPopover = false
    @State private var orderedEntries: [WordEntry] = []
    @State private var entriesByID: [String: WordEntry] = [:]
    @State private var topAnchors: [String] = []

    init(
        vocab: [WordEntry],
        aiQuotaExceeded: Bool,
        targetLanguage: String,
        locale: AppLocale,
        onQuotaExceeded: @escaping () -> Void,
        initialStory: String? = nil,
        initialSelected: Set<String> = []
    ) {
        self.vocab = vocab
        self.aiQuotaExceeded = aiQuotaExceeded
        self.targetLanguage = targetLanguage
        self.locale = locale
        self.onQuotaExceeded = onQuotaExceeded
        _story = State(initialValue: initialStory)
        _selected = State(initialValue: initialSelected)
    }

    private var selectedWords: [WordEntry] {
        EchoSelectionEngine.selectedWords(from: selected, orderedEntries: orderedEntries)
    }

    private var selectedLanguages: Set<String> {
        EchoSelectionEngine.selectedLanguages(from: selectedWords)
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

    private var parsedStory: (source: String, english: String)? {
        guard let story else { return nil }
        return UIHelpers.splitEchoStory(story)
    }

    private var canGenerate: Bool {
        !(aiQuotaExceeded || loading || selectedWords.count < 3 || hasMixedLanguageSelection)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(I18n.t(locale, "echo_title"))
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                    Text(I18n.t(locale, "echo_subtitle"))
                        .font(.subheadline)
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
                        quickButton(I18n.t(locale, "echo_yesterday"), action: selectYesterday)
                        quickButton(I18n.t(locale, "echo_random5"), action: selectRandom)
                        ForEach(Array(topAnchors.prefix(2)), id: \.self) { anchor in
                            quickButton(I18n.t(locale, "echo_anchor_prefix", ["anchor": anchor]), isAnchor: true) {
                                selectByAnchor(anchor)
                            }
                        }
                    }
                }
                .flatCard()

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(I18n.t(locale, "echo_choose_knots"))
                            .font(.headline)
                        Spacer()
                        Text(I18n.t(locale, "echo_selected_count", ["count": selectedWords.count]))
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                    }

                    LazyVStack(spacing: 8) {
                        ForEach(orderedEntries) { entry in
                            let checked = selected.contains(entry.id)
                            let lockedOut = activeSelectionLanguage != nil && entry.language != activeSelectionLanguage
                            Button {
                                toggleSelection(entry.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 8) {
                                        Text(entry.word)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(AppTheme.orange)
                                            .lineLimit(1)
                                        languageBadge(for: entry)
                                    }
                                    Text(entry.translation)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                        .lineLimit(1)
                                    let anchor = UIHelpers.getAnchor(entry)
                                    let anchorLabel = anchor == "No anchor" ? I18n.t(locale, "no_memory_anchor") : anchor
                                    Text("\(UIHelpers.formatDate(entry.createdAt, locale: locale)) · \(anchorLabel)")
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.textSecondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(11)
                                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
                            VStack(alignment: .leading, spacing: 6) {
                                Text(I18n.t(locale, "echo_story_heading").uppercased())
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(AppTheme.textSecondary)
                                StoryContentView(story: parsedStory.source, highlightedWords: selectedTerms, locale: locale)
                            }
                            .flatCard()

                            if !parsedStory.english.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(I18n.t(locale, "echo_english_heading").uppercased())
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(AppTheme.textSecondary)
                                    StoryContentView(story: parsedStory.english, locale: locale)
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
            .padding(.bottom, 96)
        }
        .onAppear {
            rebuildCaches()
        }
        .onChange(of: vocab) { _, _ in
            rebuildCaches()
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

    private func selectRandom() {
        let shuffled = orderedEntries.shuffled()
        selected = singleLanguageSelection(
            from: shuffled,
            limit: 5,
            preferredLanguage: activeSelectionLanguage ?? targetLanguage
        )
    }

    private func selectByAnchor(_ anchor: String) {
        let candidates = orderedEntries.filter { UIHelpers.getAnchor($0) == anchor }
        selected = singleLanguageSelection(
            from: candidates,
            limit: 8,
            preferredLanguage: activeSelectionLanguage ?? targetLanguage
        )
    }

    private func rebuildCaches() {
        orderedEntries = vocab
        entriesByID = EchoSelectionEngine.entriesByID(vocab)
        selected = selected.intersection(Set(vocab.map(\.id)))
        topAnchors = EchoSelectionEngine.topAnchors(from: vocab)
    }

    private func singleLanguageSelection(from candidates: [WordEntry], limit: Int, preferredLanguage: String? = nil) -> Set<String> {
        EchoSelectionEngine.singleLanguageSelection(from: candidates, limit: limit, preferredLanguage: preferredLanguage)
    }

    @MainActor
    private func generate() async {
        guard !loading, !aiQuotaExceeded, selectedWords.count >= 3, !hasMixedLanguageSelection else { return }
        loading = true
        defer { loading = false }

        do {
            let words = Array(selectedWords.prefix(8))
            let language = activeSelectionLanguage ?? targetLanguage
            story = try await AIService.generateEchoStory(words: words, targetLanguage: language)
        } catch {
            if AIService.isQuotaExceededError(error) {
                onQuotaExceeded()
                story = I18n.t(locale, "echo_story_paused")
            } else {
                story = I18n.t(locale, "echo_story_failed")
            }
        }
    }

    @ViewBuilder
    private func quickButton(_ label: String, isAnchor: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(isAnchor ? AppTheme.orangeStrong : AppTheme.textPrimary)
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(isAnchor ? AppTheme.orange.opacity(0.7) : AppTheme.cardBorder, lineWidth: 1)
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
                        Text(UIHelpers.highlightedString(UIHelpers.normalizedMarkdownLine(content), terms: highlightedWords + UIHelpers.terminologyTerms(for: locale)))
                    }
                } else {
                    Text(UIHelpers.highlightedString(UIHelpers.normalizedMarkdownLine(trimmed), terms: highlightedWords + UIHelpers.terminologyTerms(for: locale)))
                }
            }
        }
    }
}
