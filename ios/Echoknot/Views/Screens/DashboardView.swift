import SwiftUI
import UIKit

struct DashboardView: View {
    enum GroupBy: String {
        case date
        case anchor
    }

    let vocab: [WordEntry]
    let showRecentPreview: Bool
    var recentKnotsLimit: Int = 1
    var allKnotsCollapsedLimit: Int = 5
    let locale: AppLocale
    let onDelete: (String) -> Void
    let onExportKnots: (AppController.ExportFormat) -> URL?

    @State private var groupBy: GroupBy = .date
    @State private var groupedRows: [(String, [WordEntry])] = []
    @State private var selectedEntry: WordEntry?
    @State private var deleteCandidateID: String?
    @State private var showDeleteDialog = false
    @State private var exportShareItem: DashboardExportShareItem?
    @State private var showExportError = false
    @State private var isAllKnotsExpanded = false
    private var denseListMode: Bool { vocab.count >= 40 }
    private var effectiveRecentKnotsLimit: Int { max(1, min(5, recentKnotsLimit)) }
    private var effectiveAllKnotsCollapsedLimit: Int { max(5, min(30, allKnotsCollapsedLimit)) }
    private var canExpandAllKnots: Bool { vocab.count > effectiveAllKnotsCollapsedLimit }
    private var hiddenAllKnotsCount: Int { max(vocab.count - effectiveAllKnotsCollapsedLimit, 0) }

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
                VStack(alignment: .leading, spacing: 6) {
                    Text(I18n.t(locale, "header_home_title"))
                        .font(AppTheme.pageHeaderFont)
                        .tracking(0.4)
                    Text(I18n.t(locale, "header_home_subtitle", ["count": vocab.count]))
                        .font(AppTheme.pageSubtitleFont)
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
            .padding(.bottom, 24)
        }
        .sheet(item: $selectedEntry) { entry in
            KnotDetailSheet(entry: entry, locale: locale, onDelete: onDelete)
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
            recomputeGroups()
        }
        .onChange(of: groupBy) { _, _ in
            recomputeGroups()
        }
        .onChange(of: vocab) { _, _ in
            recomputeGroups()
        }
        .onChange(of: locale) { _, _ in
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

            ForEach(Array(vocab.prefix(effectiveRecentKnotsLimit))) { entry in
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
                                        symbolSize: 12,
                                        useLiquidGlassConnector: !denseListMode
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
                    .background(
                        Group {
                            let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
                            if denseListMode {
                                shape.fill(AppTheme.cardBackground.opacity(0.9))
                            } else {
                                shape.fill(.ultraThinMaterial)
                            }
                        }
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(denseListMode ? Color.white.opacity(0.42) : Color.white.opacity(0.62), lineWidth: 1)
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
                Picker("", selection: $groupBy) {
                    Text(I18n.t(locale, "by_date")).tag(GroupBy.date)
                    Text(I18n.t(locale, "by_anchor")).tag(GroupBy.anchor)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 220)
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

            if canExpandAllKnots, !isAllKnotsExpanded {
                Text(I18n.t(locale, "dashboard_more_count", ["count": hiddenAllKnotsCount]))
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            LazyVStack(alignment: .leading, spacing: 10) {
                ForEach(visibleGroupedRows, id: \.0) { group, entries in
                    groupSection(group: group, entries: entries)
                }
            }
        }
        .flatCard()
    }

    private func groupSection(group: String, entries: [WordEntry]) -> some View {
        LazyVStack(alignment: .leading, spacing: 6) {
            Text(group.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)

            ForEach(entries) { entry in
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 5) {
                        VStack(alignment: .leading, spacing: 4) {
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

                        Text("\((entry.context?.isEmpty == false ? entry.context! : I18n.t(locale, "no_memory_anchor"))) · \(UIHelpers.formatTime(entry.createdAt, locale: locale))")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    iconButton(systemName: "eye") {
                        selectedEntry = entry
                    }

                    iconButton(systemName: "trash") {
                        deleteCandidateID = entry.id
                        showDeleteDialog = true
                    }
                }
                .padding(10)
                .background {
                    let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
                    if denseListMode {
                        shape.fill(AppTheme.cardBackground.opacity(0.9))
                    } else {
                        shape.fill(.ultraThinMaterial)
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(denseListMode ? Color.white.opacity(0.42) : Color.white.opacity(0.62), lineWidth: 1)
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    selectedEntry = entry
                }
            }
        }
    }

    private func recomputeGroups() {
        var map: [String: [WordEntry]] = [:]
        var order: [String] = []
        let noAnchorLabel = I18n.t(locale, "no_memory_anchor")

        for entry in vocab {
            let rawAnchor = UIHelpers.getAnchor(entry)
            let key: String = groupBy == .date
                ? UIHelpers.formatDate(entry.createdAt, locale: locale)
                : (rawAnchor == "No anchor" ? noAnchorLabel : rawAnchor)

            if map[key] == nil { order.append(key) }
            map[key, default: []].append(entry)
        }

        groupedRows = order.map { ($0, map[$0] ?? []) }
    }

    private func exportKnots(_ format: AppController.ExportFormat) {
        guard let fileURL = onExportKnots(format) else {
            showExportError = true
            return
        }
        exportShareItem = DashboardExportShareItem(url: fileURL)
    }

    @ViewBuilder
    private func iconButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .foregroundStyle(AppTheme.textSecondary)
                .padding(7)
                .background(
                    Group {
                        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
                        if denseListMode {
                            shape.fill(Color.white.opacity(0.48))
                        } else {
                            shape.fill(.ultraThinMaterial)
                        }
                    }
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(denseListMode ? Color.white.opacity(0.40) : Color.white.opacity(0.55), lineWidth: 1)
                )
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
