import SwiftUI
import UIKit

struct DashboardView: View {
    let vocab: [WordEntry]
    let locale: AppLocale
    let streakCount: Int
    let hasStreakToday: Bool
    var dailyQuote: DailyQuote? = nil
    var isDailyQuoteLoading: Bool = false
    let onDelete: (String) -> Void
    var onEdit: ((String, WordDraft) -> Void)? = nil
    var onRefreshDetails: ((String) async throws -> WordEntry)? = nil

    @State private var selectedEntry: WordEntry?
    @State private var refreshSeed: Int = 0
    @State private var refreshRotation: Double = 0

    // MARK: – Derived data

    private var stableVocab: [WordEntry] {
        vocab.sorted { $0.createdAt < $1.createdAt }
    }

    private var heroKnot: WordEntry? {
        guard !stableVocab.isEmpty else { return nil }
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
        return stableVocab[(dayOfYear + refreshSeed) % stableVocab.count]
    }

    private var todayCount: Int {
        let range = todayRangeMs
        return vocab.filter { range.contains($0.createdAt) }.count
    }

    private var todayRangeMs: Range<Int64> {
        let start = Calendar.current.startOfDay(for: Date())
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        return Int64(start.timeIntervalSince1970 * 1000) ..< Int64(end.timeIntervalSince1970 * 1000)
    }

    private var uniqueLanguageCount: Int { Set(vocab.map(\.language)).count }
    private var echoProgressCount: Int { min(vocab.count, 3) }
    private var echoNeededCount: Int { max(3 - vocab.count, 0) }

    // MARK: – Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                homeHeader

                if vocab.isEmpty {
                    dashboardEmptyState
                } else {
                    heroKnotCard
                    statsRow
                    if vocab.count < 3 {
                        echoReadinessCard
                    }
                    recentlyAddedCard
                    dailyQuoteCard
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 132)
        }
        .sheet(item: $selectedEntry) { entry in
            KnotDetailSheet(
                entry: entry,
                locale: locale,
                onDelete: onDelete,
                onEdit: onEdit,
                onRefreshDetails: onRefreshDetails
            )
        }
    }

    // MARK: – Header

    private var homeHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(I18n.t(locale, "header_home_title"))
                .font(AppTheme.pageHeaderFont)
                .foregroundStyle(AppTheme.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.86)

            Text(I18n.t(locale, "header_home_subtitle"))
                .font(AppTheme.pageSubtitleFont)
                .foregroundStyle(AppTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            streakBadge
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var streakBadge: some View {
        HStack(spacing: 6) {
            Image(systemName: streakCount > 0 ? "flame.fill" : "leaf.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AppTheme.orangeStrong)

            if streakCount > 0 {
                Text(I18n.t(locale, "streak_label", ["count": streakCount]))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.orangeStrong)
            } else {
                Text(I18n.t(locale, "streak_start"))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            if hasStreakToday {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.syncSuccess.opacity(0.88))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(AppTheme.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    // MARK: – Hero Knot Card

    @ViewBuilder
    private var heroKnotCard: some View {
        if let knot = heroKnot {
            Button {
                selectedEntry = knot
            } label: {
                VStack(alignment: .leading, spacing: 10) {
                    // Header row
                    HStack(alignment: .center) {
                        Text(I18n.t(locale, "knot_of_day_title").uppercased())
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(AppTheme.orangeStrong)
                        Spacer()
                        Button {
                            refreshSeed += 1
                            withAnimation(.easeInOut(duration: 0.28)) {
                                refreshRotation += 360
                            }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(AppTheme.textSecondary)
                                .rotationEffect(.degrees(refreshRotation))
                                .frame(width: 28, height: 28)
                                .liquidPill(cornerRadius: 8)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(I18n.t(locale, "knot_of_day_subtitle"))
                    }

                    // Word + translation
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(UIHelpers.displayWord(knot))
                            .font(.system(size: 20, weight: .bold, design: .serif))
                            .foregroundStyle(AppTheme.orangeStrong)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .layoutPriority(1)
                        Text(knot.translation)
                            .font(.subheadline.italic())
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }

                    // Sample usage
                    if let sample = knot.sampleUsage, !sample.isEmpty {
                        Text(UIHelpers.highlightedSampleSentence(sample, knot: knot.word))
                            .font(.system(size: 13, weight: .regular, design: .rounded))
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(2)
                    } else if let context = knot.context, !context.isEmpty {
                        Text(context)
                            .font(.system(size: 13, weight: .regular, design: .rounded))
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(2)
                    }

                    // Badges
                    HStack(spacing: 6) {
                        if let pos = knot.effectiveGrammar?.partOfSpeech {
                            let posColor = AppTheme.posColor(for: pos)
                            Text(UIHelpers.wordPartOfSpeechLabel(pos, locale: locale))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(posColor)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(posColor.opacity(0.12), in: Capsule(style: .continuous))
                        }
                        Text(UIHelpers.learningLanguageLabel(knot.language, locale: locale))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(AppTheme.orangeStrong)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(AppTheme.storyHighlightBackground, in: Capsule(style: .continuous))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(SpringyButtonStyle(pressScale: 0.98))
            .flatCard()
        }
    }

    // MARK: – Stats Row

    private var statsRow: some View {
        HStack(alignment: .center, spacing: 0) {
            statItem(value: "\(todayCount)", label: I18n.t(locale, "dashboard_metric_today"), icon: "sun.max")
            Divider().frame(height: 32).opacity(0.35)
            statItem(value: "\(vocab.count)", label: I18n.t(locale, "dashboard_metric_total"), icon: "character.book.closed")
            Divider().frame(height: 32).opacity(0.35)
            statItem(value: "\(uniqueLanguageCount)", label: I18n.t(locale, "dashboard_metric_languages"), icon: "globe.europe.africa")
        }
        .flatCard()
    }

    private func statItem(value: String, label: String, icon: String) -> some View {
        VStack(alignment: .center, spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AppTheme.orangeStrong)
            Text(value)
                .font(.title3.weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)
                .monospacedDigit()
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(AppTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: – Echo Readiness

    private var echoReadinessCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(I18n.t(locale, "dashboard_echo_build_title"))
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer(minLength: 8)
                Text("\(echoProgressCount)/3")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.orangeStrong)
                    .monospacedDigit()
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(AppTheme.cardL3.opacity(0.75))
                    Capsule(style: .continuous)
                        .fill(AppTheme.orangeStrong.opacity(0.72))
                        .frame(width: proxy.size.width * (CGFloat(echoProgressCount) / 3))
                }
            }
            .frame(height: 7)

            Text(I18n.t(locale, "dashboard_echo_build_body", ["count": echoNeededCount]))
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .flatCard()
    }

    // MARK: – Recently Added

    @ViewBuilder
    private var recentlyAddedCard: some View {
        let recent = Array(stableVocab.suffix(3).reversed())
        if !recent.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(I18n.t(locale, "dashboard_recent_title").uppercased())
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(AppTheme.orangeStrong)

                VStack(spacing: 0) {
                    ForEach(Array(recent.enumerated()), id: \.element.id) { index, entry in
                        Button {
                            selectedEntry = entry
                        } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(UIHelpers.displayWord(entry))
                                        .font(.system(size: 15, weight: .semibold, design: .serif))
                                        .foregroundStyle(AppTheme.textPrimary)
                                        .lineLimit(1)
                                    Text(entry.translation)
                                        .font(.caption.italic())
                                        .foregroundStyle(AppTheme.textSecondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 6)
                                if let pos = entry.effectiveGrammar?.partOfSpeech {
                                    let c = AppTheme.posColor(for: pos)
                                    Text(UIHelpers.wordPartOfSpeechLabel(pos, locale: locale))
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(c)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(c.opacity(0.12), in: Capsule(style: .continuous))
                                        .lineLimit(1)
                                }
                            }
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(SpringyButtonStyle(pressScale: 0.99))

                        if index < recent.count - 1 {
                            Divider().opacity(0.4)
                        }
                    }
                }
            }
            .flatCard()
        }
    }

    // MARK: – Daily Quote

    @ViewBuilder
    private var dailyQuoteCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "quote.opening")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.orangeStrong)
                Text(I18n.t(locale, "dashboard_tip_title").uppercased())
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(AppTheme.orangeStrong)
                Spacer(minLength: 0)
            }

            if let quote = dailyQuote, !quote.quote.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(quote.quote)
                        .font(.system(size: 15, weight: .medium, design: .serif))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)

                    if !quote.translation.isEmpty {
                        Text(quote.translation)
                            .font(.footnote.italic())
                            .foregroundStyle(AppTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if !quote.attribution.isEmpty {
                        Text("— \(quote.attribution)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AppTheme.textSecondary.opacity(0.75))
                    }
                }
            } else if isDailyQuoteLoading {
                HStack(spacing: 8) {
                    ProgressView()
                        .tint(AppTheme.textSecondary)
                        .scaleEffect(0.8)
                    Text(I18n.t(locale, "dashboard_quote_loading"))
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            } else {
                Color.clear
                    .frame(height: 18)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 108, alignment: .leading)
        .flatCard()
    }

    // MARK: – Empty State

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
}
