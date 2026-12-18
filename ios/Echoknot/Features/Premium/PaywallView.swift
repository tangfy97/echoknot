import AuthenticationServices
import StoreKit
import SwiftUI
import UIKit

/// Echoknot Premium, sold through Apple's in-app subscriptions (StoreKit 2): Apple's own sheet
/// confirms the purchase. The page shows the feature that led here (playable), what Premium adds
/// over the free app, the two plans with their real prices, and one button that starts the trial.
/// Restore, offer codes, terms and privacy are one tap away, as App Review requires.
struct PaywallView: View {
    /// The feature that led here; the page opens on it.
    var feature: PremiumFeature?

    @Environment(AccountModel.self) private var account
    @Environment(\.dismiss) private var dismiss
    @Environment(\.purchase) private var purchase
    @State private var plans = PremiumPlans()
    @State private var selectedID = PremiumProducts.yearly
    @State private var isPurchasing = false
    @State private var purchased = false
    @State private var showRedeem = false
    @State private var message: String?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// At accessibility sizes the plans would cover the whole screen as a bar, so they join the page.
    private var plansInPage: Bool { dynamicTypeSize.isAccessibilitySize }

    private var selected: Product? { plans.product(selectedID) }

    var body: some View {
        NavigationStack {
            Group {
                if purchased {
                    PremiumWelcomeView { dismiss() }
                } else {
                    page
                }
            }
            .background(Color.paper.ignoresSafeArea())
        }
        .tint(Color.clay)
        .task { await loadPlans() }
        .onDisappear { Speaker.shared.stop() }
        .offerCodeRedemption(isPresented: $showRedeem) { _ in
            Task { await finishIfPremium() }
        }
        .alert("Echoknot Premium", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message ?? "")
        }
    }

    private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                PaywallHero(feature: feature)
                FeatureDemo(feature: feature)
                ComparisonTable()
                if account.isEligibleForTrial, let trial = plans.trial {
                    TrialTimeline(period: trial)
                }
                if plansInPage {
                    purchaseControls
                }
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.bottom, 24)
            .frame(maxWidth: Metrics.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .floatingBar {
            if !plansInPage { purchaseBar }
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                }
                .accessibilityLabel("Close")
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Restore") { Task { await restore() } }
                    .disabled(isPurchasing)
            }
        }
    }

    // MARK: Plans and the purchase button

    private var purchaseBar: some View {
        purchaseControls
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 16)
            .padding(.bottom, 8)
            .frame(maxWidth: Metrics.readableWidth)
            .frame(maxWidth: .infinity)
            .modifier(PurchaseBarBackground())
    }

    private var purchaseControls: some View {
        VStack(spacing: 12) {
            switch plans.state {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 120)
            case .failed:
                VStack(spacing: 8) {
                    Text("Unable to load the plans. Check your connection and try again.")
                        .font(.subheadline)
                        .foregroundStyle(Color.muted)
                        .multilineTextAlignment(.center)
                    Button("Try again") { Task { await loadPlans() } }
                        .secondaryAction()
                        .buttonBorderShape(.capsule)
                }
                .frame(maxWidth: .infinity, minHeight: 120)
            case .loaded:
                PlanPicker(plans: plans, selectedID: $selectedID, showsTrial: account.isEligibleForTrial)
                Button { Task { await buy() } } label: {
                    VStack(spacing: 2) {
                        if isPurchasing {
                            ProgressView().tint(Color.onAccent)
                        } else {
                            Text(buttonTitle)
                                .font(.headline)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 28)
                }
                .primaryAction()
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .disabled(isPurchasing || selected == nil)
                if let selected {
                    Text(terms(for: selected))
                        .font(.footnote)
                        .foregroundStyle(Color.muted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 16) { legalLinks }
                    VStack(spacing: 12) { legalLinks }
                }
                .font(.footnote)
                .buttonStyle(.borderless)
                .tint(Color.muted)
            }
        }
    }

    @ViewBuilder private var legalLinks: some View {
        Link("Terms of use", destination: Links.terms)
        Link("Privacy policy", destination: Links.privacy)
        Button("Redeem code") { showRedeem = true }
    }

    private var startsTrial: Bool {
        account.isEligibleForTrial && selected?.subscription?.introductoryOffer?.paymentMode == .freeTrial
    }

    private var buttonTitle: LocalizedStringKey {
        if startsTrial, let period = selected?.subscription?.introductoryOffer?.period {
            return "Try \(TrialTimeline.text(for: period)) free"
        }
        return "Subscribe"
    }

    /// What is charged and when, next to the button, as App Review requires.
    private func terms(for product: Product) -> String {
        let price = product.displayPrice
        let yearly = product.subscription?.subscriptionPeriod.unit == .year
        if startsTrial, let period = product.subscription?.introductoryOffer?.period {
            let trial = TrialTimeline.text(for: period)
            return yearly
                ? String(localized: "\(trial) free, then \(price) a year. Renews automatically; cancel any time in Settings.")
                : String(localized: "\(trial) free, then \(price) a month. Renews automatically; cancel any time in Settings.")
        }
        return yearly
            ? String(localized: "\(price) a year. Renews automatically; cancel any time in Settings.")
            : String(localized: "\(price) a month. Renews automatically; cancel any time in Settings.")
    }

    // MARK: Actions

    /// Loads the plans and keeps a plan selected: yearly when it's there, otherwise the first one,
    /// so the button never waits on a plan the store didn't return.
    private func loadPlans() async {
        await plans.load()
        if plans.product(selectedID) == nil, let first = plans.products.first {
            selectedID = first.id
        }
    }

    private func buy() async {
        guard let product = selected, !isPurchasing else { return }
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            switch try await purchase(product) {
            case let .success(.verified(transaction)):
                await transaction.finish()
                await finishIfPremium()
            case .success(.unverified):
                message = String(localized: "The App Store couldn't confirm the purchase. Try Restore.")
            case .pending:
                message = String(localized: "The purchase is waiting for approval. Premium opens once it's approved.")
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = error.localizedDescription
        }
    }

    private func restore() async {
        await account.restorePurchases()
        if account.hasPremium {
            await finishIfPremium()
        } else if account.errorMessage == nil {
            message = String(localized: "No subscription to restore on this Apple Account.")
        }
    }

    private func finishIfPremium() async {
        await account.refreshPremium()
        guard account.hasPremium else { return }
        Speaker.shared.stop()
        withAnimation(.spring(bounce: 0)) { purchased = true }
    }
}

/// The bar's material, as other bottom bars in the app.
private struct PurchaseBarBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) { content } else { content.background(.bar) }
    }
}

// MARK: - Products

/// The subscription group's plans, loaded once per paywall.
@MainActor
@Observable
final class PremiumPlans {
    enum State { case loading, loaded, failed }

    private(set) var state: State = .loading
    private(set) var products: [Product] = []

    func product(_ id: String) -> Product? { products.first { $0.id == id } }

    /// The yearly plan's free trial, if it has one.
    var trial: Product.SubscriptionPeriod? {
        guard let offer = product(PremiumProducts.yearly)?.subscription?.introductoryOffer,
              offer.paymentMode == .freeTrial else { return nil }
        return offer.period
    }

    /// How much less the yearly plan costs than twelve months, in whole percent.
    var yearlySaving: Int? {
        guard let yearly = product(PremiumProducts.yearly), let monthly = product(PremiumProducts.monthly),
              monthly.price > 0 else { return nil }
        let ratio = NSDecimalNumber(decimal: yearly.price / (monthly.price * 12)).doubleValue
        let saving = Int(((1 - ratio) * 100).rounded())
        return saving >= 5 ? saving : nil
    }

    func load() async {
        state = .loading
        do {
            let loaded = try await Product.products(for: PremiumProducts.all)
            products = PremiumProducts.all.compactMap { id in loaded.first { $0.id == id } }
            state = products.isEmpty ? .failed : .loaded
        } catch {
            state = .failed
        }
    }
}

/// Yearly and monthly side by side; yearly marked with its trial and saving.
private struct PlanPicker: View {
    let plans: PremiumPlans
    @Binding var selectedID: String
    let showsTrial: Bool

    var body: some View {
        // Tiles share the height of the taller one, and no more.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { tiles }
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 12) { tiles }
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var tiles: some View {
        ForEach(plans.products, id: \.id) { product in
            PlanTile(
                product: product,
                badge: badge(for: product),
                isSelected: product.id == selectedID
            ) {
                selectedID = product.id
            }
        }
    }

    private func badge(for product: Product) -> String? {
        guard product.id == PremiumProducts.yearly else { return nil }
        if showsTrial, let trial = plans.trial {
            return String(localized: "\(TrialTimeline.text(for: trial)) free")
        }
        if let saving = plans.yearlySaving {
            return String(localized: "Save \(saving)%")
        }
        return nil
    }
}

private struct PlanTile: View {
    let product: Product
    let badge: String?
    let isSelected: Bool
    let select: () -> Void

    private var isYearly: Bool { product.subscription?.subscriptionPeriod.unit == .year }

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(isYearly ? "Yearly" : "Monthly")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.ink)
                    Spacer(minLength: 4)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelected ? Color.clay : Color.fieldBorder)
                        .accessibilityHidden(true)
                }
                Text(product.displayPrice)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.ink)
                    .monospacedDigit()
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(Color.muted)
                    .monospacedDigit()
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isSelected ? Color.clay : Color.fieldBorder, lineWidth: isSelected ? 2 : 1)
            }
            // The trial or saving sits on the tile's top edge, like a tab.
            .overlay(alignment: .topLeading) {
                if let badge {
                    Text(badge)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.onAccent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.clay, in: .capsule)
                        .offset(x: 12, y: -10)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// "a year · 2,00 € a month" for the yearly plan; "a month" for the monthly one.
    private var detail: String {
        guard isYearly else { return String(localized: "a month") }
        let perMonth = (product.price / 12).formatted(product.priceFormatStyle)
        return String(localized: "a year · \(perMonth) a month")
    }
}

// MARK: - The page

private struct PaywallHero: View {
    let feature: PremiumFeature?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Echoknot Premium")
                .font(.knotTitle)
                .foregroundStyle(Color.ink)
            Text(promise)
                .font(.title3)
                .foregroundStyle(Color.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 8)
    }

    private var promise: LocalizedStringKey {
        switch feature {
        case .listen, nil: "Hear your stories in a natural voice, learn every word in full, and keep it all."
        case .fullEntries: "Grammar, phrases and origin for every word you save."
        case .moreStories: "Up to \(AILimits.premiumStories) stories a day, read in a natural voice."
        case .practice, .sentenceCheck: "Recall your words in new sentences, and write your own, corrected."
        case .backup: "Your words and stories, backed up and on all your devices."
        case .ankiExport: "Your words as an Anki deck, and backed up on all your devices."
        }
    }
}

/// The feature that led here, working: a story preview that plays, a full entry, or backup.
private struct FeatureDemo: View {
    let feature: PremiumFeature?

    var body: some View {
        switch feature?.page ?? .listen {
        case .listen: ListenDemo()
        case .deeper: DeeperPicture().demoCard()
        case .practice: PracticePicture().demoCard()
        case .keep: KeepPicture().demoCard()
        }
    }
}

private extension View {
    func demoCard() -> some View {
        padding(Metrics.margin)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentGroup()
            .accessibilityElement(children: .combine)
    }
}

/// The first lines of the learner's latest story (or a sample), and a button per voice: the
/// device's, free, then Premium's natural voices. Each reads the same lines, marking each word, so
/// the difference is heard, not described.
private struct ListenDemo: View {
    @Environment(LibraryStore.self) private var library
    private var speaker: Speaker { .shared }

    var body: some View {
        // The latest story, else the everyday line in the language being learned.
        let echo = library.echoes.first
        let language = echo?.language ?? library.preferences.learningLanguage
        let text = echo.map { Self.preview(of: $0.story) } ?? language.voicePreviewLine
        let playing = speaker.speakingID?.hasPrefix(Self.idPrefix) == true
        VStack(alignment: .leading, spacing: 16) {
            Highlight.text(text, terms: echo?.words ?? [], spoken: playing ? speaker.spokenRange : nil)
                .markedWords()
                .font(.story)
                .foregroundStyle(Color.ink)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
            FlowLayout(spacing: 8) {
                VoiceTry(name: Text(verbatim: UIDevice.current.model), systemImage: "iphone", choice: .device, text: text, language: language)
                ForEach(language.naturalVoices) { voice in
                    VoiceTry(name: Text(verbatim: voice.name), systemImage: "waveform", choice: .natural(voice), text: text, language: language)
                }
            }
        }
        .padding(Metrics.margin)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentGroup()
        .onDisappear { if speaker.speakingID?.hasPrefix(Self.idPrefix) == true { speaker.stop() } }
    }

    static let idPrefix = "paywall-preview:"
    static func id(_ choice: VoiceChoice) -> String { idPrefix + (choice.naturalVoice?.id ?? "device") }

    /// The first two sentences: enough to hear it, not the whole story.
    static func preview(of story: String) -> String {
        var sentences: [String] = []
        story.enumerateSubstrings(in: story.startIndex..., options: .bySentences) { sentence, _, _, stop in
            if let sentence { sentences.append(sentence) }
            if sentences.count == 2 { stop = true }
        }
        let joined = sentences.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        return joined.isEmpty ? story : joined
    }
}

/// One voice reading the preview: the one playing is filled; a tap on it stops.
private struct VoiceTry: View {
    let name: Text
    let systemImage: String
    let choice: VoiceChoice
    let text: String
    let language: LearningLanguage

    private var speaker: Speaker { .shared }

    var body: some View {
        let id = ListenDemo.id(choice)
        let playing = speaker.isSpeaking(id)
        Button {
            if playing {
                speaker.stop()
            } else {
                speaker.speak(text, language: language, id: id, trying: choice)
            }
        } label: {
            Label {
                name
            } icon: {
                if playing && speaker.isPreparing {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: playing ? "stop.fill" : systemImage)
                        .contentTransition(.symbolEffect(.replace))
                }
            }
            .font(.subheadline.weight(.semibold))
            .fixedSize()
        }
        .nativeAction(prominent: playing)
        .buttonBorderShape(.capsule)
        .accessibilityAddTraits(playing ? .isSelected : [])
    }
}

/// Free against Premium, row by row.
private struct ComparisonTable: View {
    private struct Row: Identifiable {
        let id: String
        let systemImage: String
        let title: LocalizedStringKey
        let free: LocalizedStringKey?
        let premium: LocalizedStringKey?
    }

    private let rows: [Row] = [
        Row(id: "voices", systemImage: "waveform", title: "Natural voices", free: nil, premium: nil),
        Row(id: "practice", systemImage: "pencil.and.list.clipboard", title: "Recall practice", free: nil, premium: nil),
        Row(id: "check", systemImage: "checkmark.bubble", title: "Sentence checks", free: nil, premium: nil),
        Row(id: "full", systemImage: "text.book.closed", title: "Full word entries", free: "\(AILimits.freeFullEntries) a day", premium: "\(AILimits.premiumFullEntries) a day"),
        Row(id: "stories", systemImage: "quote.bubble", title: "Stories", free: "\(AILimits.freeStories) a day", premium: "\(AILimits.premiumStories) a day"),
        Row(id: "fills", systemImage: "sparkles", title: "Quick word fills", free: "\(AILimits.freeFills) a day", premium: "\(AILimits.premiumFills) a day"),
        Row(id: "backup", systemImage: "icloud", title: "Backup and sync", free: nil, premium: nil),
        Row(id: "anki", systemImage: "rectangle.on.rectangle.angled", title: "Export for Anki", free: nil, premium: nil),
    ]

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 0) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                Text("Free")
                    .gridColumnAlignment(.center)
                    .foregroundStyle(Color.muted)
                Text("Premium")
                    .gridColumnAlignment(.center)
                    .foregroundStyle(Color.clay)
            }
            .font(.subheadline.weight(.semibold))
            .padding(.bottom, 10)

            ForEach(rows) { row in
                Divider().overlay(Color.hairline)
                GridRow {
                    Label(row.title, systemImage: row.systemImage)
                        .labelStyle(.iconColumn)
                        .foregroundStyle(Color.ink)
                    cell(row.free, included: row.free != nil, premium: false)
                    cell(row.premium, included: true, premium: true)
                }
                .padding(.vertical, 12)
            }
        }
        .font(.subheadline)
        .padding(Metrics.margin)
        .contentGroup()
    }

    @ViewBuilder
    private func cell(_ text: LocalizedStringKey?, included: Bool, premium: Bool) -> some View {
        if let text {
            Text(text)
                .fontWeight(premium ? .semibold : .regular)
                .foregroundStyle(premium ? Color.ink : Color.muted)
                .multilineTextAlignment(.center)
                .monospacedDigit()
        } else if included {
            Image(systemName: "checkmark")
                .fontWeight(.semibold)
                .foregroundStyle(Color.clay)
                .accessibilityLabel("Included")
        } else {
            Image(systemName: "minus")
                .foregroundStyle(Color.fieldBorder)
                .accessibilityLabel("Not included")
        }
    }
}

/// A full entry: forms and a phrase.
private struct DeeperPicture: View {
    @Environment(LibraryStore.self) private var library

    var body: some View {
        let knot = library.knots.first { $0.hasFullEntry && $0.grammar != nil }
        let forms = knot.flatMap { knot in
            knot.grammar?.normalized(for: knot.language).map { KnotForms.forms(of: $0, language: knot.language, word: knot.word) }
        } ?? []
        let sample = Sample.of(library.preferences.learningLanguage)
        let shown = forms.isEmpty ? sample.forms : Array(forms.prefix(4))
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(knot?.displayWord ?? sample.word)
                    .font(.knotWord)
                    .foregroundStyle(Color.ink)
                Text(knot?.translation ?? Sample.meaning)
                    .font(.subheadline)
                    .foregroundStyle(Color.muted)
            }
            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 10) {
                ForEach(Array(stride(from: 0, to: shown.count, by: 2)), id: \.self) { index in
                    GridRow {
                        form(shown[index])
                        if index + 1 < shown.count { form(shown[index + 1]) }
                    }
                }
            }
        }
    }

    private func form(_ form: (String, String)) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(form.0)
                .font(.footnote)
                .foregroundStyle(Color.muted)
            Text(form.1)
                .font(.story)
                .foregroundStyle(Color.ink)
        }
    }
}

/// A word recalled in a new sentence, and a sentence of the learner's corrected.
private struct PracticePicture: View {
    @Environment(LibraryStore.self) private var library

    var body: some View {
        let sample = Sample.of(library.preferences.learningLanguage)
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(AttributedString(sample.practiceBefore) + Self.marked(sample.practiceAnswer) + AttributedString(sample.practiceAfter))
                    .font(.story)
                    .foregroundStyle(Color.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.clay)
                    .accessibilityLabel("Right")
            }
            Divider().overlay(Color.hairline)
            VStack(alignment: .leading, spacing: 4) {
                Text(Self.change(sample))
                    .font(.story)
                Text(sample.checkedSentence)
                    .font(.subheadline)
                    .foregroundStyle(Color.muted)
            }
        }
    }

    private static func marked(_ word: String) -> AttributedString {
        var text = AttributedString(word)
        text.backgroundColor = Color.highlight
        text.foregroundColor = Color.highlightInk
        return text
    }

    private static func change(_ sample: Sample) -> AttributedString {
        var from = AttributedString(sample.checkFrom)
        from.strikethroughStyle = .single
        from.foregroundColor = Color.muted
        var to = AttributedString(sample.checkTo)
        to.foregroundColor = Color.ink
        return from + AttributedString("  →  ") + to
    }
}

/// The learner's own words, each backed up.
private struct KeepPicture: View {
    @Environment(LibraryStore.self) private var library

    var body: some View {
        let knots = library.knots.filter { !$0.needsMeaning }.prefix(3)
        let sample = Sample.of(library.preferences.learningLanguage)
        let rows: [(String, String)] = knots.count == 3
            ? knots.map { ($0.displayWord, $0.translation) }
            : [
                (sample.word, Sample.meaning),
                (sample.wordCozy, Sample.meaningCozy),
                (sample.wordWalk, Sample.meaningWalk),
            ]
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 { Divider().overlay(Color.hairline) }
                HStack(spacing: 12) {
                    Text(row.0)
                        .font(.knotWord)
                        .foregroundStyle(Color.ink)
                    Text(row.1)
                        .font(.subheadline)
                        .foregroundStyle(Color.muted)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Image(systemName: "checkmark.icloud")
                        .foregroundStyle(Color.clay)
                }
                .padding(.vertical, 10)
            }
        }
    }
}

/// What the trial means, in two steps: everything today, the plan only after the trial.
struct TrialTimeline: View {
    let period: Product.SubscriptionPeriod

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            step(systemImage: "lock.open", title: "Today", detail: "Everything in Premium, free")
            step(systemImage: "calendar", title: "In \(Self.text(for: period))", detail: "Your plan starts. Cancel any time before.")
        }
        .padding(Metrics.margin)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentGroup()
    }

    private func step(systemImage: String, title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Color.muted)
            }
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(Color.clay)
        }
        .labelStyle(.iconColumn)
    }

    /// "1 week", "3 days", in the reader's language.
    static func text(for period: Product.SubscriptionPeriod) -> String {
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .full
        var components = DateComponents()
        switch period.unit {
        case .day: components.day = period.value
        case .week: components.weekOfMonth = period.value
        case .month: components.month = period.value
        case .year: components.year = period.value
        @unknown default: components.day = period.value
        }
        formatter.allowedUnits = [.day, .weekOfMonth, .month, .year]
        return formatter.string(from: components) ?? ""
    }
}

/// Stand-ins until the learner has knots of their own (the page then shows theirs), in the
/// language they learn. Meanings follow the interface language.
private struct Sample {
    let word: String
    let forms: [(String, String)]
    let wordCozy: String
    let wordWalk: String
    let practiceBefore: String
    let practiceAnswer: String
    let practiceAfter: String
    let checkFrom: String
    let checkTo: String
    let checkedSentence: String

    static var meaning: String { String(localized: "a bicycle") }
    static var meaningCozy: String { String(localized: "warm and pleasant") }
    static var meaningWalk: String { String(localized: "to go on foot") }

    static func of(_ language: LearningLanguage) -> Sample {
        let plural = String(localized: "Plural")
        let phrases = String(localized: "Phrases")
        return switch language {
        case .dutch: Sample(
            word: "de fiets", forms: [(plural, "fietsen"), (phrases, "met de fiets")],
            wordCozy: "gezellig", wordWalk: "lopen",
            practiceBefore: "Ik ga met de ", practiceAnswer: "fiets", practiceAfter: " naar het station.",
            checkFrom: "Zij gaan", checkTo: "Zij gaat", checkedSentence: "Zij gaat met de fiets naar haar werk.")
        case .spanish: Sample(
            word: "la bicicleta", forms: [(plural, "las bicicletas"), (phrases, "en bicicleta")],
            wordCozy: "acogedor", wordWalk: "caminar",
            practiceBefore: "Voy a la estación en ", practiceAnswer: "bicicleta", practiceAfter: ".",
            checkFrom: "Ella ir", checkTo: "Ella va", checkedSentence: "Ella va al trabajo en bicicleta.")
        case .french: Sample(
            word: "le vélo", forms: [(plural, "les vélos"), (phrases, "à vélo")],
            wordCozy: "douillet", wordWalk: "marcher",
            practiceBefore: "Je vais à la gare à ", practiceAnswer: "vélo", practiceAfter: ".",
            checkFrom: "Elle aller", checkTo: "Elle va", checkedSentence: "Elle va au travail à vélo.")
        case .german: Sample(
            word: "das Fahrrad", forms: [(plural, "die Fahrräder"), (phrases, "mit dem Fahrrad")],
            wordCozy: "gemütlich", wordWalk: "gehen",
            practiceBefore: "Ich fahre mit dem ", practiceAnswer: "Fahrrad", practiceAfter: " zum Bahnhof.",
            checkFrom: "Sie fahren", checkTo: "Sie fährt", checkedSentence: "Sie fährt mit dem Fahrrad zur Arbeit.")
        case .japanese: Sample(
            word: "自転車", forms: [(phrases, "自転車で")],
            wordCozy: "居心地がいい", wordWalk: "歩く",
            practiceBefore: "駅まで", practiceAnswer: "自転車", practiceAfter: "で行きます。",
            checkFrom: "自転車を", checkTo: "自転車で", checkedSentence: "彼女は自転車で仕事に行きます。")
        case .korean: Sample(
            word: "자전거", forms: [(phrases, "자전거로")],
            wordCozy: "아늑하다", wordWalk: "걷다",
            practiceBefore: "저는 ", practiceAnswer: "자전거", practiceAfter: "로 역에 가요.",
            checkFrom: "자전거를", checkTo: "자전거로", checkedSentence: "그녀는 자전거로 출근해요.")
        case .italian: Sample(
            word: "la bicicletta", forms: [(plural, "le biciclette"), (phrases, "in bicicletta")],
            wordCozy: "accogliente", wordWalk: "camminare",
            practiceBefore: "Vado alla stazione in ", practiceAnswer: "bicicletta", practiceAfter: ".",
            checkFrom: "Lei andare", checkTo: "Lei va", checkedSentence: "Lei va al lavoro in bicicletta.")
        case .portuguese: Sample(
            word: "a bicicleta", forms: [(plural, "as bicicletas"), (phrases, "de bicicleta")],
            wordCozy: "acolhedor", wordWalk: "caminhar",
            practiceBefore: "Vou para a estação de ", practiceAnswer: "bicicleta", practiceAfter: ".",
            checkFrom: "Ela ir", checkTo: "Ela vai", checkedSentence: "Ela vai para o trabalho de bicicleta.")
        case .chinese: Sample(
            word: "自行车", forms: [(phrases, "骑自行车")],
            wordCozy: "温馨", wordWalk: "走路",
            practiceBefore: "我骑", practiceAnswer: "自行车", practiceAfter: "去车站。",
            checkFrom: "去上班骑自行车", checkTo: "骑自行车去上班", checkedSentence: "她骑自行车去上班。")
        case .norwegian: Sample(
            word: "en sykkel", forms: [(plural, "sykler"), (phrases, "på sykkel")],
            wordCozy: "koselig", wordWalk: "gå",
            practiceBefore: "Jeg tar ", practiceAnswer: "sykkelen", practiceAfter: " til stasjonen.",
            checkFrom: "Hun sykle", checkTo: "Hun sykler", checkedSentence: "Hun sykler til jobben.")
        case .swedish: Sample(
            word: "en cykel", forms: [(plural, "cyklar"), (phrases, "på cykel")],
            wordCozy: "mysig", wordWalk: "gå",
            practiceBefore: "Jag tar ", practiceAnswer: "cykeln", practiceAfter: " till stationen.",
            checkFrom: "Hon cykla", checkTo: "Hon cyklar", checkedSentence: "Hon cyklar till jobbet.")
        case .english: Sample(
            word: "the bike", forms: [(plural, "bikes"), (phrases, "by bike")],
            wordCozy: "cozy", wordWalk: "to walk",
            practiceBefore: "I ride my ", practiceAnswer: "bike", practiceAfter: " to the station.",
            checkFrom: "She go", checkTo: "She goes", checkedSentence: "She goes to work by bike.")
        }
    }
}

// MARK: - After the purchase

/// Premium is on: each thing it opened, ready to use right here.
struct PremiumWelcomeView: View {
    var onDone: () -> Void

    @Environment(AccountModel.self) private var account
    @Environment(LibraryStore.self) private var library
    @Environment(\.colorScheme) private var colorScheme
    private var speaker: Speaker { .shared }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(.largeTitle))
                        .foregroundStyle(Color.clay)
                        .accessibilityHidden(true)
                    Text("You're Premium")
                        .font(.knotTitle)
                        .foregroundStyle(Color.ink)
                }
                .padding(.top, 24)

                VStack(spacing: 0) {
                    listenRow
                    Divider().overlay(Color.hairline)
                    row(systemImage: "text.book.closed", title: "Full word entries", value: "\(AILimits.premiumFullEntries) a day")
                    Divider().overlay(Color.hairline)
                    row(systemImage: "quote.bubble", title: "Stories", value: "\(AILimits.premiumStories) a day")
                    Divider().overlay(Color.hairline)
                    row(systemImage: "pencil.and.list.clipboard", title: "Recall practice", value: nil)
                    Divider().overlay(Color.hairline)
                    row(systemImage: "checkmark.bubble", title: "Sentence checks", value: nil)
                    Divider().overlay(Color.hairline)
                    backupRow
                }
                .padding(.horizontal, Metrics.margin)
                .contentGroup()
            }
            .padding(.horizontal, Metrics.margin)
            .frame(maxWidth: Metrics.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .floatingBar {
            ActionBar {
                Button("Done") {
                    speaker.stop()
                    onDone()
                }
            }
        }
        .background(Color.paper.ignoresSafeArea())
    }

    /// Plays the latest story here, so the first Premium moment is hearing it.
    @ViewBuilder private var listenRow: some View {
        let latest = library.echoes.first
        HStack(spacing: 12) {
            Label("Natural voices", systemImage: "waveform")
                .labelStyle(.iconColumn)
                .foregroundStyle(Color.ink)
            Spacer(minLength: 8)
            if let latest {
                let playing = speaker.isSpeaking(latest.id)
                Button {
                    speaker.toggle(latest.story, language: latest.language, id: latest.id)
                } label: {
                    ListenLabel(
                        title: playing && !speaker.isPaused && !speaker.isPreparing ? "Pause" : "Play latest",
                        systemImage: playing && !speaker.isPaused ? "pause.fill" : "play.fill",
                        isLoading: playing && speaker.isPreparing
                    )
                }
                .secondaryAction()
                .buttonBorderShape(.capsule)
            } else {
                included
            }
        }
        .padding(.vertical, 14)
    }

    @ViewBuilder private var backupRow: some View {
        if account.isSignedIn {
            row(systemImage: "icloud", title: "Backup and sync", value: nil)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Label("Backup and sync", systemImage: "icloud")
                    .labelStyle(.iconColumn)
                    .foregroundStyle(Color.ink)
                SignInWithAppleButton(.signIn) { request in
                    account.prepareAppleRequest(request)
                } onCompletion: { result in
                    Task { await account.completeAppleSignIn(result) }
                }
                .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                .frame(height: 48)
                .clipShape(.capsule)
                .disabled(account.isWorking)
            }
            .padding(.vertical, 14)
        }
    }

    private func row(systemImage: String, title: LocalizedStringKey, value: LocalizedStringKey?) -> some View {
        HStack(spacing: 12) {
            Label(title, systemImage: systemImage)
                .labelStyle(.iconColumn)
                .foregroundStyle(Color.ink)
            Spacer(minLength: 8)
            if let value {
                Text(value)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ink)
                    .monospacedDigit()
            }
            included
        }
        .padding(.vertical, 14)
    }

    private var included: some View {
        Image(systemName: "checkmark")
            .fontWeight(.semibold)
            .foregroundStyle(Color.clay)
            .accessibilityLabel("Included")
    }
}
