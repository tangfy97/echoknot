import AuthenticationServices
import StoreKit
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(LibraryStore.self) private var library
    @Environment(AIModel.self) private var ai
    @Environment(AccountModel.self) private var account
    @Environment(SyncEngine.self) private var sync
    @Environment(\.requestAIConsent) private var requestAIConsent
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme

    @State private var showPaywall = false
    @State private var showManageSubscription = false
    @State private var exportDocument: ExportDocument?
    @State private var showImporter = false
    @State private var importMessage: String?
    @State private var confirmDeleteEverything = false
    @State private var confirmDeleteAccount = false

    var body: some View {
        NavigationStack {
            Form {
                learningSection
                aiSection
                premiumSection
                backupSection
                dataSection
                appearanceSection
                aboutSection
            }
            .paperBackground()
            // The tab bar names the screen; no title here.
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .manageSubscriptionsSheet(isPresented: $showManageSubscription)
            .fileExporter(
                isPresented: Binding(get: { exportDocument != nil }, set: { if !$0 { exportDocument = nil } }),
                document: exportDocument,
                contentType: exportDocument?.contentType ?? .json,
                defaultFilename: exportDocument?.filename
            ) { _ in exportDocument = nil }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
                importFile(result)
            }
            .alert("Import", isPresented: Binding(get: { importMessage != nil }, set: { if !$0 { importMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(importMessage ?? "")
            }
            .alert("Account", isPresented: Binding(get: { account.errorMessage != nil }, set: { if !$0 { account.errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(account.errorMessage ?? "")
            }
            .confirmationDialog("Delete all knots and stories?", isPresented: $confirmDeleteEverything, titleVisibility: .visible) {
                Button("Delete everything", role: .destructive) { library.deleteEverything() }
            } message: {
                Text(account.syncUserID == nil
                     ? "This removes them from this iPhone. It can't be undone."
                     : "This removes them from this iPhone and from your backup. It can't be undone.")
            }
            .confirmationDialog("Delete your Echoknot account?", isPresented: $confirmDeleteAccount, titleVisibility: .visible) {
                Button("Delete account", role: .destructive) {
                    Task { await account.deleteAccount() }
                }
            } message: {
                Text("This deletes your cloud backup and signs you out. Knots on this iPhone stay.")
            }
        }
    }

    // MARK: Sections

    private var learningSection: some View {
        Section(titled: "Learning") {
            Picker(selection: preference(\.learningLanguage)) {
                ForEach(LearningLanguage.choices()) { Text($0.displayName).tag($0) }
            } label: {
                title("Language", systemImage: "character.bubble")
            }
            Picker(selection: preference(\.level)) {
                ForEach(ProficiencyLevel.allCases, id: \.self) { Text($0.label).tag($0) }
            } label: {
                title("Level", systemImage: "chart.bar")
            }
            Stepper(value: preference(\.echoSentences), in: Preferences.echoSentenceRange) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Story length")
                            .foregroundStyle(Color.ink)
                        Text("^[\(library.preferences.echoSentences) sentence](inflect: true)")
                            .font(.subheadline)
                            .foregroundStyle(Color.muted)
                            .contentTransition(.numericText())
                    }
                } icon: {
                    Image(systemName: "text.alignleft")
                }
                .labelStyle(.iconColumn)
            }
        }
        .listRowBackground(Color.card)
    }

    private var aiSection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { ai.isAllowed },
                set: { allowed in
                    if allowed {
                        requestAIConsent()
                    } else {
                        library.updatePreferences { $0.aiConsent = .declined }
                    }
                }
            )) {
                title("Use AI", systemImage: "sparkles")
            }
            if ai.isAllowed {
                LabeledContent {
                    Text("\(ai.fillLimit - ai.fillsLeft) of \(ai.fillLimit)").monospacedDigit()
                } label: {
                    title("Word fills today", systemImage: "character.cursor.ibeam")
                }
                LabeledContent {
                    Text("\(ai.storyLimit - ai.storiesLeft) of \(ai.storyLimit)").monospacedDigit()
                } label: {
                    title("Stories today", systemImage: "book")
                }
            }
        } header: {
            GroupTitle("AI")
        } footer: {
            Text("Words you ask about are sent to Echoknot's server and Alibaba Cloud's Qwen model. Limits reset at midnight.")
        }
        .listRowBackground(Color.card)
    }

    @ViewBuilder
    private var premiumSection: some View {
        if account.canSubscribe {
            Section {
                if account.hasPremium {
                    LabeledContent {
                        Text("Active")
                    } label: {
                        title("Echoknot Premium", systemImage: "sparkles")
                    }
                    Button { showManageSubscription = true } label: { row("Manage subscription", systemImage: "creditcard", opensElsewhere: true) }
                } else {
                    Button {
                        showPaywall = true
                    } label: {
                        LabeledContent {
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color.muted)
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Echoknot Premium")
                                        .foregroundStyle(Color.ink)
                                    Text("Backup and more AI each day")
                                        .font(.subheadline)
                                        .foregroundStyle(Color.muted)
                                }
                            } icon: {
                                Image(systemName: "sparkles")
                            }
                            .labelStyle(.iconColumn)
                        }
                    }
                }
            }
            .listRowBackground(Color.card)
        }
    }

    @ViewBuilder
    private var backupSection: some View {
        if account.isSignedIn || account.hasPremium {
            Section {
                if let profile = account.session.profile {
                    LabeledContent {
                        Text(profile.primaryLabel)
                    } label: {
                        title("Apple account", systemImage: "person.crop.circle")
                    }
                    if account.hasPremium {
                        LabeledContent {
                            Text(syncStatus)
                        } label: {
                            title("Backup", systemImage: "icloud")
                        }
                        Button { Task { await sync.syncNow() } } label: { row("Back up now", systemImage: "arrow.triangle.2.circlepath") }
                            .disabled(sync.status == .syncing)
                    }
                    Button { account.signOut() } label: { row("Sign out", systemImage: "rectangle.portrait.and.arrow.right") }
                    Button { confirmDeleteAccount = true } label: {
                        Label("Delete account", systemImage: "person.crop.circle.badge.xmark")
                            .labelStyle(IconColumnLabelStyle(iconColor: .destructive))
                            .foregroundStyle(Color.destructive)
                    }
                } else {
                    SignInWithAppleButton(.signIn) { request in
                        account.prepareAppleRequest(request)
                    } onCompletion: { result in
                        Task { await account.completeAppleSignIn(result) }
                    }
                    .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                    .frame(minHeight: 44)
                    .disabled(account.isWorking)
                }
            } header: {
                GroupTitle("Backup")
            } footer: {
                if !account.isSignedIn {
                    Text("Sign in to back up your knots and keep them in step across your devices.")
                }
            }
            .listRowBackground(Color.card)
        }
    }

    private var syncStatus: String {
        switch sync.status {
        case .off: String(localized: "Off")
        case .syncing: String(localized: "Backing up…")
        case let .upToDate(date): String(localized: "Up to date, \(date.formatted(date: .omitted, time: .shortened))")
        case let .failed(message): message
        }
    }

    private var dataSection: some View {
        Section(titled: "Your data") {
            Button { export(.json) } label: { row("Export as JSON", systemImage: "curlybraces") }
            Button { export(.pdf) } label: { row("Export as PDF", systemImage: "doc.richtext") }
            Button { showImporter = true } label: { row("Import from a file", systemImage: "square.and.arrow.down") }
            Button { confirmDeleteEverything = true } label: {
                Label("Delete all knots and stories", systemImage: "trash")
                    .labelStyle(IconColumnLabelStyle(iconColor: .destructive))
                    .foregroundStyle(Color.destructive)
            }
        }
        .listRowBackground(Color.card)
    }

    private var appearanceSection: some View {
        Section(titled: "Appearance") {
            Picker(selection: preference(\.theme)) {
                ForEach(ThemeMode.allCases, id: \.self) { Text($0.label).tag($0) }
            } label: {
                title("Theme", systemImage: "circle.lefthalf.filled")
            }
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            } label: {
                row("App language", systemImage: "globe", opensElsewhere: true)
            }
        }
        .listRowBackground(Color.card)
    }

    private var aboutSection: some View {
        Section {
            Link(destination: Links.privacy) { row("Privacy policy", systemImage: "hand.raised", opensElsewhere: true) }
            Link(destination: Links.terms) { row("Terms of use", systemImage: "doc.text", opensElsewhere: true) }
            Link(destination: Links.support) { row("Help and support", systemImage: "questionmark.circle", opensElsewhere: true) }
        } footer: {
            Text(versionText)
        }
        .listRowBackground(Color.card)
    }

    /// A row title with its symbol in the icon column.
    private func title(_ key: LocalizedStringKey, systemImage: String) -> some View {
        Label(key, systemImage: systemImage)
            .labelStyle(.iconColumn)
            .foregroundStyle(Color.ink)
    }

    /// An action row: a clay symbol in the icon column, an ink title, and an arrow when it leaves the app.
    private func row(_ title: LocalizedStringKey, systemImage: String, opensElsewhere: Bool = false) -> some View {
        HStack {
            self.title(title, systemImage: systemImage)
            Spacer(minLength: 8)
            if opensElsewhere {
                Image(systemName: "arrow.up.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.muted)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(.rect)
    }

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return "Echoknot \(version) (\(build))"
    }

    // MARK: Actions

    private func preference<Value>(_ keyPath: WritableKeyPath<Preferences, Value>) -> Binding<Value> {
        Binding(
            get: { library.preferences[keyPath: keyPath] },
            set: { value in library.updatePreferences { $0[keyPath: keyPath] = value } }
        )
    }

    private func export(_ type: ExportDocument.Kind) {
        switch type {
        case .json:
            guard let data = try? LibraryTransfer.exportJSON(knots: library.knots, echoes: library.echoes, preferences: library.preferences) else { return }
            exportDocument = ExportDocument(kind: .json, data: data)
        case .pdf:
            exportDocument = ExportDocument(kind: .pdf, data: LibraryTransfer.exportPDF(knots: library.knots))
        }
    }

    private func importFile(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            let summary = try library.importExport(Data(contentsOf: url))
            importMessage = String(AttributedString(localized: "Added ^[\(summary.knots) knot](inflect: true) and ^[\(summary.echoes) story](inflect: true).").characters)
        } catch {
            importMessage = error.userMessage
        }
    }
}

/// A JSON or PDF export for the system's save sheet.
struct ExportDocument: FileDocument {
    enum Kind { case json, pdf }

    static let readableContentTypes: [UTType] = [.json, .pdf]

    let kind: Kind
    let data: Data

    init(kind: Kind, data: Data) {
        self.kind = kind
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        kind = configuration.contentType == .pdf ? .pdf : .json
        data = configuration.file.regularFileContents ?? Data()
    }

    var contentType: UTType { kind == .pdf ? .pdf : .json }

    var filename: String {
        "Echoknot \(Date.now.formatted(.iso8601.year().month().day()))"
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// The subscription, with the terms Apple requires next to the purchase button.
struct PaywallView: View {
    @Environment(AccountModel.self) private var account
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let productID = account.productID {
            SubscriptionStoreView(productIDs: [productID]) {
                VStack(spacing: 16) {
                    Image(systemName: "icloud.and.arrow.up")
                        .font(.system(.largeTitle))
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                    Text("Echoknot Premium")
                        .font(.system(.largeTitle, design: .serif).weight(.semibold))
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Back up your knots and sync your devices", systemImage: "checkmark")
                        Label("\(AILimits.premiumFills) word fills and \(AILimits.premiumStories) stories a day", systemImage: "checkmark")
                    }
                    .font(.body)
                }
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .storeButton(.visible, for: .restorePurchases, .redeemCode, .policies)
            .subscriptionStorePolicyDestination(url: Links.privacy, for: .privacyPolicy)
            .subscriptionStorePolicyDestination(url: Links.terms, for: .termsOfService)
            .subscriptionStoreControlStyle(.prominentPicker)
            .background(Color.paper.ignoresSafeArea())
            .onInAppPurchaseCompletion { _, result in
                if case .success(.success) = result { dismiss() }
            }
        }
    }
}
