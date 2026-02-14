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
    @State private var selectedEntry: WordEntry?
    @State private var deleteCandidateID: String?
    @State private var showDeleteDialog = false

    private var sorted: [WordEntry] {
        vocab.sorted { $0.createdAt > $1.createdAt }
    }

    private var grouped: [(String, [WordEntry])] {
        var map: [String: [WordEntry]] = [:]
        var order: [String] = []

        for entry in sorted {
            let rawAnchor = UIHelpers.getAnchor(entry)
            let key: String = groupBy == .date
                ? UIHelpers.formatDate(entry.createdAt, locale: locale)
                : (rawAnchor == "No anchor" ? I18n.t(locale, "no_memory_anchor") : rawAnchor)

            if map[key] == nil { order.append(key) }
            map[key, default: []].append(entry)
        }

        return order.map { ($0, map[$0] ?? []) }
    }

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

            ForEach(Array(sorted.prefix(3))) { entry in
                Button {
                    selectedEntry = entry
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.word)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text(entry.translation)
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.orange)
                            }
                            Spacer()
                            Text(UIHelpers.formatDate(entry.createdAt, locale: locale))
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        if let usage = entry.sampleUsage, !usage.isEmpty {
                            Text(usage)
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textSecondary)
                                .lineLimit(2)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.cardBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(AppTheme.cardBorder, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 10))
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

            VStack(alignment: .leading, spacing: 10) {
                ForEach(grouped, id: \.0) { group, entries in
                    groupSection(group: group, entries: entries)
                }
            }
        }
        .flatCard()
    }

    private func groupSection(group: String, entries: [WordEntry]) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(group.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)

            ForEach(entries) { entry in
                HStack(spacing: 10) {
                    Button {
                        selectedEntry = entry
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(entry.word) · \(entry.translation)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)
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
                .background(AppTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(AppTheme.cardBorder, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
    }

    @ViewBuilder
    private func iconButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .foregroundStyle(AppTheme.textSecondary)
                .padding(7)
                .background(AppTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(AppTheme.cardBorder, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }
}
