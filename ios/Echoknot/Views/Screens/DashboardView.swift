import SwiftUI

struct DashboardView: View {
    enum GroupBy: String {
        case date
        case anchor
    }

    let vocab: [WordEntry]
    let showRecentPreview: Bool
    let locale: AppLocale
    let onDelete: (String) -> Void

    @State private var groupBy: GroupBy = .date
    @State private var groupedRows: [(String, [WordEntry])] = []
    @State private var selectedEntry: WordEntry?
    @State private var deleteCandidateID: String?
    @State private var showDeleteDialog = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(I18n.t(locale, "header_home_title"))
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                    Text(I18n.t(locale, "header_home_subtitle", ["count": vocab.count]))
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                if vocab.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "link")
                            .font(.system(size: 30, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)
                        Text(I18n.t(locale, "empty_knots"))
                            .multilineTextAlignment(.center)
                            .font(.subheadline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
                    .flatCard()
                } else {
                    if showRecentPreview {
                        recentSection
                    }
                    allKnotsSection
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 96)
        }
        .sheet(item: $selectedEntry) { entry in
            KnotDetailSheet(entry: entry, locale: locale, onDelete: onDelete)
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
        .onAppear {
            recomputeGroups()
        }
        .onChange(of: groupBy) { _, _ in
            recomputeGroups()
        }
        .onChange(of: vocab) { _, _ in
            recomputeGroups()
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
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

            ForEach(Array(vocab.prefix(3))) { entry in
                Button {
                    selectedEntry = entry
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 8) {
                                    KnotLinkedPairView(
                                        source: entry.word,
                                        target: entry.translation,
                                        sourceFont: .subheadline.weight(.semibold),
                                        targetFont: .subheadline,
                                        sourceColor: AppTheme.orange,
                                        targetColor: AppTheme.textPrimary,
                                        lineLimit: 1,
                                        symbolSize: 12
                                    )
                                    Spacer(minLength: 4)
                                    languageBadge(for: entry)
                                }
                            }
                            Spacer()
                            Text(UIHelpers.formatDate(entry.createdAt, locale: locale))
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        if let usage = entry.sampleUsage, !usage.isEmpty {
                            Text(UIHelpers.highlightedSampleSentence(usage, knot: entry.word))
                                .lineLimit(2)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.white.opacity(0.62), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .flatCard()
    }

    private var allKnotsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Text(I18n.t(locale, "all_knots"))
                        .font(.headline)
                    InfoHintView(label: I18n.t(locale, "all_knots"), text: I18n.t(locale, "hint_all_knots"))
                }
                Spacer()
                Picker("", selection: $groupBy) {
                    Text(I18n.t(locale, "by_date")).tag(GroupBy.date)
                    Text(I18n.t(locale, "by_anchor")).tag(GroupBy.anchor)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 220)
            }

            LazyVStack(alignment: .leading, spacing: 10) {
                ForEach(groupedRows, id: \.0) { group, entries in
                    groupSection(group: group, entries: entries)
                }
            }
        }
        .flatCard()
    }

    private func groupSection(group: String, entries: [WordEntry]) -> some View {
        LazyVStack(alignment: .leading, spacing: 7) {
            Text(group.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)

            ForEach(entries) { entry in
                HStack(spacing: 10) {
                    Button {
                        selectedEntry = entry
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
                                    symbolSize: 12
                                )
                                languageBadge(for: entry)
                            }
                            Text("\((entry.context?.isEmpty == false ? entry.context! : I18n.t(locale, "no_memory_anchor"))) · \(UIHelpers.formatTime(entry.createdAt, locale: locale))")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)

                    iconButton(systemName: "eye") {
                        selectedEntry = entry
                    }

                    iconButton(systemName: "trash") {
                        deleteCandidateID = entry.id
                        showDeleteDialog = true
                    }
                }
                .padding(10)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.62), lineWidth: 1)
                )
            }
        }
    }

    private func recomputeGroups() {
        var map: [String: [WordEntry]] = [:]
        var order: [String] = []

        for entry in vocab {
            let rawAnchor = UIHelpers.getAnchor(entry)
            let key: String = groupBy == .date
                ? UIHelpers.formatDate(entry.createdAt, locale: locale)
                : (rawAnchor == "No anchor" ? I18n.t(locale, "no_memory_anchor") : rawAnchor)

            if map[key] == nil { order.append(key) }
            map[key, default: []].append(entry)
        }

        groupedRows = order.map { ($0, map[$0] ?? []) }
    }

    @ViewBuilder
    private func iconButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .foregroundStyle(AppTheme.textSecondary)
                .padding(7)
                .liquidPill(cornerRadius: 8)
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
