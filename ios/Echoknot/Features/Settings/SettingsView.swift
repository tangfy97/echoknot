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
            .libraryBackground()
            .navigationTitle("Settings")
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
        Section("Learning") {
            Picker("Language", selection: preference(\.learningLanguage)) {
                ForEach(LearningLanguage.choices()) { Text($0.displayName).tag($0) }
            }
            Picker("Level", selection: preference(\.level)) {
                ForEach(ProficiencyLevel.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            Stepper(value: preference(\.echoSentences), in: Preferences.echoSentenceRange) {
                LabeledContent("Story length") {
                    Text("^[\(library.preferences.echoSentences) sentence](inflect: true)")
                }
            }
        }
        .listRowBackground(Palette.surface)
    }

    private var aiSection: some View {
        Section {
            Toggle("Use AI", isOn: Binding(
                get: { ai.isAllowed },
                set: { allowed in
                    if allowed {
                        requestAIConsent()
                    } else {
                        library.updatePreferences { $0.aiConsent = .declined }
                    }
                }
            ))
            if ai.isAllowed {
                LabeledContent("Word fills today", value: String(localized: "\(ai.fillLimit - ai.fillsLeft) of \(ai.fillLimit)"))
                LabeledContent("Stories today", value: String(localized: "\(ai.storyLimit - ai.storiesLeft) of \(ai.storyLimit)"))
            }
        } header: {
            Text("AI")
        } footer: {
            Text("Words you ask about are sent to Echoknot's server and Alibaba Cloud's Qwen model. Limits reset at midnight.")
        }
        .listRowBackground(Palette.surface)
    }

    @ViewBuilder
    private var premiumSection: some View {
        if account.canSubscribe {
            Section {
                if account.hasPremium {
                    LabeledContent("Echoknot Premium", value: String(localized: "Active"))
                    Button("Manage subscription") { showManageSubscription = true }
                } else {
                    Button {
                        showPaywall = true
                    } label: {
                        LabeledContent {
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Palette.secondaryText)
                        } label: {
                            Text("Echoknot Premium")
                                .foregroundStyle(.primary)
                            Text("Backup and more AI each day")
                        }
                    }
                }
            }
            .listRowBackground(Palette.surface)
        }
    }

    @ViewBuilder
    private var backupSection: some View {
        if account.isSignedIn || account.hasPremium {
            Section {
                if let profile = account.session.profile {
                    LabeledContent("Apple account", value: profile.primaryLabel)
                    if account.hasPremium {
                        LabeledContent("Backup", value: syncStatus)
                        Button("Back up now") { Task { await sync.syncNow() } }
                            .disabled(sync.status == .syncing)
                    }
                    Button("Sign out") { account.signOut() }
                    Button("Delete account", role: .destructive) { confirmDeleteAccount = true }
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
                Text("Backup")
            } footer: {
                if !account.isSignedIn {
                    Text("Sign in to back up your knots and keep them in step across your devices.")
                }
            }
            .listRowBackground(Palette.surface)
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
        Section("Your data") {
            Button("Export as JSON") { export(.json) }
            Button("Export as PDF") { export(.pdf) }
            Button("Import from a file") { showImporter = true }
            Button("Delete all knots and stories", role: .destructive) { confirmDeleteEverything = true }
        }
        .listRowBackground(Palette.surface)
    }

    private var appearanceSection: some View {
        Section("Appearance") {
            Picker("Theme", selection: preference(\.theme)) {
                ForEach(ThemeMode.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            Button("App language") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        }
        .listRowBackground(Palette.surface)
    }

    private var aboutSection: some View {
        Section {
            Link("Privacy policy", destination: Links.privacy)
            Link("Terms of use", destination: Links.terms)
            Link("Help and support", destination: Links.support)
        } footer: {
            Text(versionText)
        }
        .listRowBackground(Palette.surface)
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
            .background(Palette.background.ignoresSafeArea())
            .onInAppPurchaseCompletion { _, result in
                if case .success(.success) = result { dismiss() }
            }
        }
    }
}
