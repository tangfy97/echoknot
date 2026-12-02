import AuthenticationServices
import StoreKit
import SwiftUI

/// Apple's subscription store for Echoknot Premium. The system shows the plans, price, trial,
/// renewal terms, restore, offer codes and the policies; above them, what Premium adds, drawn
/// as the screens it opens. After a purchase it offers to turn on backup.
struct PaywallView: View {
    /// The feature that led here; its picture comes first.
    var feature: PremiumFeature?

    @Environment(AccountModel.self) private var account
    @Environment(\.dismiss) private var dismiss
    @State private var purchased = false
    @State private var trial: Product.SubscriptionPeriod?

    var body: some View {
        Group {
            if purchased {
                PremiumWelcomeView { dismiss() }
            } else {
                store
            }
        }
        .tint(Color.clay)
        .task {
            let yearly = try? await Product.products(for: [PremiumProducts.yearly]).first
            trial = yearly?.subscription?.introductoryOffer.flatMap { $0.paymentMode == .freeTrial ? $0.period : nil }
        }
    }

    private var store: some View {
        SubscriptionStoreView(groupID: PremiumProducts.groupID) {
            PaywallPitch(first: feature?.page ?? .listen, trial: account.isEligibleForTrial ? trial : nil)
        }
        .subscriptionStoreControlStyle(.prominentPicker)
        .subscriptionStoreButtonLabel(.multiline)
        .storeButton(.visible, for: .restorePurchases, .redeemCode, .policies)
        .storeButton(.visible, for: .cancellation)
        .subscriptionStorePolicyDestination(url: Links.privacy, for: .privacyPolicy)
        .subscriptionStorePolicyDestination(url: Links.terms, for: .termsOfService)
        .subscriptionStorePickerItemBackground(Color.card)
        .background(Color.paper.ignoresSafeArea())
        .onInAppPurchaseCompletion { _, result in
            guard case .success(.success) = result else { return }
            await account.refreshPremium()
            if account.isSignedIn {
                dismiss()
            } else {
                withAnimation(.spring(bounce: 0)) { purchased = true }
            }
        }
    }
}

// MARK: - The pitch

private struct PaywallPitch: View {
    let first: PremiumPage
    let trial: Product.SubscriptionPeriod?

    private var pages: [PremiumPage] {
        [first] + PremiumPage.allCases.filter { $0 != first }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            Text("Echoknot Premium")
                .font(.knotTitle)
                .foregroundStyle(Color.ink)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)

            ForEach(pages) { page in
                PitchPage(page: page)
            }

            if let trial {
                TrialTimeline(period: trial)
            }
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 32)
        .padding(.bottom, 8)
        .frame(maxWidth: Metrics.readableWidth)
        .frame(maxWidth: .infinity)
    }
}

private struct PitchPage: View {
    let page: PremiumPage

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(.title3, design: .serif).weight(.semibold))
                .foregroundStyle(Color.ink)
            picture
                .padding(Metrics.margin)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentGroup()
                .accessibilityHidden(true)
        }
    }

    private var title: LocalizedStringKey {
        switch page {
        case .listen: "Listen to your stories"
        case .deeper: "Every word in full"
        case .keep: "Safe on all your devices"
        }
    }

    @ViewBuilder private var picture: some View {
        switch page {
        case .listen: ListenPicture()
        case .deeper: DeeperPicture()
        case .keep: KeepPicture()
        }
    }
}

/// A story being read, the word under the voice marked, and the player.
private struct ListenPicture: View {
    @Environment(LibraryStore.self) private var library

    var body: some View {
        let echo = library.echoes.first
        let story = echo?.story ?? Sample.story
        let words = echo?.words ?? [Sample.wordBike, Sample.wordCozy]
        VStack(alignment: .leading, spacing: 16) {
            Text(Highlight.attributed(story, terms: words, spoken: Self.secondWord(in: story)))
                .font(.story)
                .foregroundStyle(Color.ink)
                .lineSpacing(5)
                .lineLimit(4)
            HStack(spacing: 12) {
                Image(systemName: "pause.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.onAccent)
                    .frame(width: 40, height: 40)
                    .background(Color.clay, in: .circle)
                Capsule()
                    .fill(Color.hairline)
                    .frame(height: 4)
                    .overlay(alignment: .leading) {
                        GeometryReader { proxy in
                            Capsule().fill(Color.clay).frame(width: proxy.size.width * 0.35)
                        }
                    }
                Image(systemName: "tortoise")
                    .foregroundStyle(Color.muted)
            }
        }
    }

    /// The second word, so the picture shows a story already under way.
    private static func secondWord(in text: String) -> NSRange? {
        var ranges: [NSRange] = []
        text.enumerateSubstrings(in: text.startIndex..., options: .byWords) { _, range, _, stop in
            ranges.append(NSRange(range, in: text))
            if ranges.count == 2 { stop = true }
        }
        return ranges.count == 2 ? ranges[1] : ranges.first
    }
}

/// A full entry: forms and a phrase, then today's Premium allowance.
private struct DeeperPicture: View {
    @Environment(LibraryStore.self) private var library

    var body: some View {
        let knot = library.knots.first { $0.hasFullEntry && $0.grammar != nil }
        let grammar = knot?.grammar?.normalized(for: knot!.language)
        let forms = grammar.map { KnotForms.forms(of: $0, language: knot!.language, word: knot!.word) } ?? []
        let shown = forms.isEmpty ? Self.sampleForms : Array(forms.prefix(4))
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(knot?.displayWord ?? Sample.word)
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
            HStack(spacing: 8) {
                allowance("^[\(AILimits.premiumFills) word](inflect: true) a day")
                allowance("^[\(AILimits.premiumStories) story](inflect: true) a day")
            }
        }
    }

    private static let sampleForms: [(String, String)] = [
        (String(localized: "Plural"), Sample.plural),
        (String(localized: "Phrases"), Sample.phrase),
    ]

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

    private func allowance(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Color.highlightInk)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.highlight, in: .capsule)
    }
}

/// The learner's own words, each backed up.
private struct KeepPicture: View {
    @Environment(LibraryStore.self) private var library

    var body: some View {
        let knots = library.knots.filter { !$0.needsMeaning }.prefix(3)
        let rows: [(String, String)] = knots.count == 3
            ? knots.map { ($0.displayWord, $0.translation) }
            : [
                (Sample.word, Sample.meaning),
                (Sample.wordCozy, Sample.meaningCozy),
                (Sample.wordWalk, Sample.meaningWalk),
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
private struct TrialTimeline: View {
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

/// Stand-ins until the learner has stories and knots of their own: the pictures then show theirs.
private enum Sample {
    static let story = "I take the bike to the station. It is cozy in the morning."
    static let wordBike = "bike"
    static let wordCozy = "cozy"
    static let word = "the bike"
    static let meaning = "a bicycle"
    static let plural = "bikes"
    static let phrase = "by bike"
    static let meaningCozy = "warm and pleasant"
    static let wordWalk = "to walk"
    static let meaningWalk = "to go on foot"
}

// MARK: - After the purchase

/// Premium is on; one step turns on backup.
struct PremiumWelcomeView: View {
    var onDone: () -> Void

    @Environment(AccountModel.self) private var account
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 32) {
            Spacer()
            VStack(spacing: 16) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(.largeTitle))
                    .imageScale(.large)
                    .foregroundStyle(Color.clay)
                    .accessibilityHidden(true)
                Text("You're Premium")
                    .font(.knotTitle)
                    .foregroundStyle(Color.ink)
            }
            Spacer()
            VStack(spacing: 12) {
                Text("Back up your knots")
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                SignInWithAppleButton(.signIn) { request in
                    account.prepareAppleRequest(request)
                } onCompletion: { result in
                    Task {
                        await account.completeAppleSignIn(result)
                        if account.isSignedIn { onDone() }
                    }
                }
                .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                .frame(height: 50)
                .clipShape(.capsule)
                .disabled(account.isWorking)
                Button("Later", action: onDone)
                    .frame(minHeight: 44)
            }
        }
        .padding(Metrics.margin)
        .frame(maxWidth: Metrics.readableWidth)
        .frame(maxWidth: .infinity)
        .background(Color.paper.ignoresSafeArea())
    }
}
