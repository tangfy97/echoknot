import AuthenticationServices
import StoreKit
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(LibraryStore.self) private var library
    @Environment(AIModel.self) private var ai
    @Environment(AccountModel.self) private var account
    @Environment(SyncEngine.self) private var sync
    @Environment(\.requestAIConsent) private var requestAIConsent
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.showPaywall) private var showPaywall
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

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
                languageSection
                aboutSection
            }
            .paperBackground()
            .groupedMargins()
            // The tab bar names the screen; no title here.
            .toolbar(.hidden, for: .navigationBar)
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
                     ? "This removes them from this device. It can't be undone."
                     : "This removes them from this device and from your backup. It can't be undone.")
            }
            .confirmationDialog("Delete your Echoknot account?", isPresented: $confirmDeleteAccount, titleVisibility: .visible) {
                Button("Delete account", role: .destructive) {
                    Task { await account.deleteAccount() }
                }
            } message: {
                Text("This deletes your cloud backup and signs you out. Knots on this device stay.")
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
            NavigationLink {
                VoicePickerView(language: library.preferences.learningLanguage)
            } label: {
                LabeledContent {
                    Text(verbatim: voiceName)
                        .foregroundStyle(Color.muted)
                } label: {
                    title("Voice", systemImage: "waveform")
                }
            }
            // A menu cuts its value short at accessibility sizes; three levels fit as rows.
            if dynamicTypeSize.isAccessibilitySize {
                levelPicker.pickerStyle(.inline)
            } else {
                levelPicker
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

    /// The voice reading the learning language: its natural voice with Premium, else this device's.
    private var voiceName: String {
        Speaker.shared.voiceInUse(for: library.preferences.learningLanguage).naturalVoice?.name ?? UIDevice.current.model
    }

    private var aiSection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { ai.isAllowed },
                set: { allowed in
                    if allowed {
                        requestAIConsent {}
                    } else {
                        library.updatePreferences { $0.aiConsent = .declined }
                    }
                }
            )) {
                title("Use AI", systemImage: "sparkles")
            }
            if ai.isAllowed {
                LabeledContent {
                    Text("\(ai.fillsLeft) of \(ai.fillLimit) left").monospacedDigit().foregroundStyle(Color.muted)
                } label: {
                    title("Word fills today", systemImage: "character.cursor.ibeam")
                }
                if let left = ai.fullEntriesLeft {
                    LabeledContent {
                        Text("\(left) of \(ai.fullEntryLimit) left").monospacedDigit().foregroundStyle(Color.muted)
                    } label: {
                        title("Full entries today", systemImage: "text.book.closed")
                    }
                }
                LabeledContent {
                    Text("\(ai.storiesLeft) of \(ai.storyLimit) left").monospacedDigit().foregroundStyle(Color.muted)
                } label: {
                    title("Stories today", systemImage: "book")
                }
            }
        } header: {
            GroupTitle("AI")
        } footer: {
            Text("Words you ask about are sent to Echoknot's server and Alibaba Cloud's Qwen model. What you play in a natural voice is read by Microsoft Azure. Limits reset at midnight.")
                .foregroundStyle(Color.muted)
        }
        .listRowBackground(Color.card)
    }

    private var premiumSection: some View {
        Section {
            if account.hasPremium {
                LabeledContent {
                    Text("Active")
                        .foregroundStyle(Color.muted)
                } label: {
                    title("Echoknot Premium", systemImage: "sparkles")
                }
                Button { showManageSubscription = true } label: { row("Manage subscription", systemImage: "creditcard", opensElsewhere: true) }
            } else {
                Button {
                    showPaywall(nil)
                } label: {
                    HStack {
                        // At accessibility sizes the trial tag moves under the title (and the
                        // icon column drops its symbol), so the name keeps whole words.
                        Label {
                            if dynamicTypeSize.isAccessibilitySize {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Echoknot Premium")
                                        .foregroundStyle(Color.ink)
                                    trialTag
                                }
                            } else {
                                Text("Echoknot Premium")
                                    .foregroundStyle(Color.ink)
                            }
                        } icon: {
                            Image(systemName: "sparkles")
                        }
                        .labelStyle(.iconColumn)
                        Spacer(minLength: 8)
                        if !dynamicTypeSize.isAccessibilitySize {
                            trialTag
                        }
                        Image(systemName: "chevron.forward")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color.muted)
                            .accessibilityHidden(true)
                    }
                    .contentShape(.rect)
                }
            }
        }
        .listRowBackground(Color.card)
    }

    @ViewBuilder
    private var backupSection: some View {
        if account.isSignedIn || account.hasPremium {
            Section {
                if let profile = account.session.profile {
                    LabeledContent {
                        Text(profile.primaryLabel)
                            .foregroundStyle(Color.muted)
                    } label: {
                        title("Apple account", systemImage: "person.crop.circle")
                    }
                    if account.hasPremium {
                        LabeledContent {
                            Text(syncStatus)
                                .foregroundStyle(Color.muted)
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
                        .foregroundStyle(Color.muted)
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
                .disabled(library.knots.isEmpty)
            Button { export(.pdf) } label: { row("Export as PDF", systemImage: "doc.richtext") }
                .disabled(library.knots.isEmpty)
            Button { export(.anki) } label: { row("Export for Anki", systemImage: "rectangle.on.rectangle.angled") }
                .disabled(library.knots.isEmpty)
            Button { showImporter = true } label: { row("Import from a file", systemImage: "square.and.arrow.down") }
            Button { confirmDeleteEverything = true } label: {
                Label("Delete all knots and stories", systemImage: "trash")
                    .labelStyle(IconColumnLabelStyle(iconColor: .destructive))
                    .foregroundStyle(Color.destructive)
            }
            .disabled(library.knots.isEmpty && library.echoes.isEmpty)
        }
        .listRowBackground(Color.card)
    }

    private var languageSection: some View {
        Section {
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
                .foregroundStyle(Color.muted)
        }
        .listRowBackground(Color.card)
    }

    private var levelPicker: some View {
        Picker(selection: preference(\.level)) {
            ForEach(ProficiencyLevel.allCases, id: \.self) { Text($0.label).tag($0) }
        } label: {
            title("Level", systemImage: "chart.bar")
        }
    }

    @ViewBuilder private var trialTag: some View {
        if account.isEligibleForTrial {
            Text("Try free")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.onAccent)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color.clay, in: .capsule)
        }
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
        case .anki:
            guard account.allows(.ankiExport) else { return showPaywall(.ankiExport) }
            exportDocument = ExportDocument(kind: .anki, data: LibraryTransfer.exportAnki(knots: library.knots))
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

/// A JSON, PDF or Anki export for the system's save sheet.
struct ExportDocument: FileDocument {
    enum Kind { case json, pdf, anki }

    static let readableContentTypes: [UTType] = [.json, .pdf, .commaSeparatedText]

    let kind: Kind
    let data: Data

    init(kind: Kind, data: Data) {
        self.kind = kind
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        kind = switch configuration.contentType {
        case .pdf: .pdf
        case .commaSeparatedText: .anki
        default: .json
        }
        data = configuration.file.regularFileContents ?? Data()
    }

    var contentType: UTType {
        switch kind {
        case .json: .json
        case .pdf: .pdf
        case .anki: .commaSeparatedText
        }
    }

    var filename: String {
        "Echoknot \(Date.now.formatted(.iso8601.year().month().day()))"
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
