import AVFAudio
import NaturalLanguage
import SwiftUI
import UIKit
import UniformTypeIdentifiers

private enum EchoLabSessionState {
    static var isUnlocked = false
}

struct EchoLabView: View {
    let locale: AppLocale
    let libraryItems: [EchoLabLibraryItem]
    let recentRuns: [EchoLabRun]
    let knotBridge: EchoLabKnotBridge
    let onSaveRun: (EchoLabRun) -> Void
    let onSaveSentenceToLibrary: (EchoLabSentence) -> Void
    let onDeleteLibraryItem: (String) -> Void
    let onBack: () -> Void

    @State private var isUnlocked = EchoLabSessionState.isUnlocked

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            if isUnlocked {
                EchoLabUnlockedWorkspace(
                    locale: locale,
                    libraryItems: libraryItems,
                    recentRuns: recentRuns,
                    knotBridge: knotBridge,
                    onSaveRun: onSaveRun,
                    onSaveSentenceToLibrary: onSaveSentenceToLibrary,
                    onDeleteLibraryItem: onDeleteLibraryItem
                )
            } else {
                EchoLabAccessGate(locale: locale) {
                    isUnlocked = true
                    EchoLabSessionState.isUnlocked = true
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 20)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button {
                    onBack()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                        Text(I18n.t(locale, "modal_close"))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .liquidPill(cornerRadius: 10)
                }
                .buttonStyle(.plain)

                Spacer()
                Text(I18n.t(locale, "echo_lab_internal_badge"))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .liquidPill(cornerRadius: 8)
            }

            Text(I18n.t(locale, "echo_lab_title"))
                .font(AppTheme.pageHeaderFont)
                .tracking(0.3)

            Text(I18n.t(locale, "echo_lab_subtitle"))
                .font(AppTheme.pageSubtitleFont)
                .foregroundStyle(AppTheme.textSecondary)
        }
    }

}

private struct EchoLabAccessGate: View {
    let locale: AppLocale
    let onUnlock: () -> Void

    @State private var enteredAccessCode = ""
    @State private var configuredAccessCode = EchoLabAIService.configuredAccessCode()
    @State private var isInvalidCode = false
    @State private var shouldFocusInput = true

    private var accessErrorText: String? {
        if configuredAccessCode == nil {
            return I18n.t(locale, "echo_lab_code_not_configured")
        }
        if isInvalidCode {
            return I18n.t(locale, "echo_lab_code_invalid")
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(I18n.t(locale, "echo_lab_gate_title"))
                .font(.headline)

            Text(I18n.t(locale, "echo_lab_gate_body"))
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)

            HStack(spacing: 8) {
                EchoLabAccessCodeField(
                    placeholder: I18n.t(locale, "echo_lab_access_code"),
                    text: $enteredAccessCode,
                    isFirstResponder: $shouldFocusInput,
                    onSubmit: unlockEchoLab
                )
                .frame(height: 36)

                Button {
                    pasteFromClipboard(into: &enteredAccessCode)
                    shouldFocusInput = true
                } label: {
                    Image(systemName: "doc.on.clipboard")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Paste access code")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(AppTheme.cardBackground.opacity(0.92))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(AppTheme.glassPillStroke, lineWidth: 1)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                shouldFocusInput = true
            }

            if let accessErrorText {
                Text(accessErrorText)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Button {
                unlockEchoLab()
            } label: {
                Text(I18n.t(locale, "echo_lab_unlock"))
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .foregroundStyle(.white)
                    .background(AppTheme.orange, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(SpringyButtonStyle(pressScale: 0.96))
            .disabled(
                configuredAccessCode == nil ||
                enteredAccessCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            )
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AppTheme.cardBackground.opacity(0.94))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(AppTheme.cardBorder, lineWidth: 1)
        )
        .onAppear {
            configuredAccessCode = EchoLabAIService.configuredAccessCode()
            shouldFocusInput = true
        }
        .onChange(of: enteredAccessCode) { _, _ in
            if isInvalidCode {
                isInvalidCode = false
            }
        }
    }

    private func unlockEchoLab() {
        guard let configuredAccessCode else {
            return
        }

        let entered = enteredAccessCode.trimmingCharacters(in: .whitespacesAndNewlines)
        let expected = configuredAccessCode.trimmingCharacters(in: .whitespacesAndNewlines)
        if !entered.isEmpty, entered.localizedCaseInsensitiveCompare(expected) == .orderedSame {
            isInvalidCode = false
            enteredAccessCode = ""
            shouldFocusInput = false
            dismissKeyboard()
            onUnlock()
            return
        }

        isInvalidCode = true
        shouldFocusInput = true
    }

    private func pasteFromClipboard(into value: inout String) {
#if canImport(UIKit)
        if let pasted = UIPasteboard.general.string?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !pasted.isEmpty {
            value = pasted
        }
#endif
    }

    private func dismissKeyboard() {
#if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
#endif
    }
}

private struct EchoLabAccessCodeField: UIViewRepresentable {
    let placeholder: String
    @Binding var text: String
    @Binding var isFirstResponder: Bool
    let onSubmit: () -> Void

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField(frame: .zero)
        field.borderStyle = .none
        field.placeholder = placeholder
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.keyboardType = .default
        field.returnKeyType = .go
        field.clearButtonMode = .whileEditing
        field.textColor = UIColor(AppTheme.textPrimary)
        field.tintColor = UIColor(AppTheme.orange)
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.textChanged(_:)), for: .editingChanged)
        return field
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        if uiView.text != text {
            uiView.text = text
        }

        if isFirstResponder {
            if !uiView.isFirstResponder {
                uiView.becomeFirstResponder()
            }
        } else if uiView.isFirstResponder {
            uiView.resignFirstResponder()
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, isFirstResponder: $isFirstResponder, onSubmit: onSubmit)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        @Binding private var text: String
        @Binding private var isFirstResponder: Bool
        private let onSubmit: () -> Void

        init(text: Binding<String>, isFirstResponder: Binding<Bool>, onSubmit: @escaping () -> Void) {
            _text = text
            _isFirstResponder = isFirstResponder
            self.onSubmit = onSubmit
        }

        @objc func textChanged(_ sender: UITextField) {
            text = sender.text ?? ""
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            onSubmit()
            return true
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            isFirstResponder = true
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            isFirstResponder = false
        }
    }
}

private struct EchoLabUnlockedWorkspace: View {
    private enum SourceMode: String, CaseIterable, Identifiable {
        case text
        case url
        case audio

        var id: String { rawValue }
    }

    private enum InputField: Hashable {
        case topic
        case text
        case url
    }

    private enum GenerationStage: Equatable {
        case preparing
        case scrapingWebsite
        case transcribingAudio
        case extractingSentences
        case finalizing

        var progress: Double {
            switch self {
            case .preparing:
                return 0.08
            case .scrapingWebsite:
                return 0.26
            case .transcribingAudio:
                return 0.44
            case .extractingSentences:
                return 0.74
            case .finalizing:
                return 0.95
            }
        }

        var labelKey: String {
            switch self {
            case .preparing:
                return "echo_lab_status_preparing"
            case .scrapingWebsite:
                return "echo_lab_status_scraping"
            case .transcribingAudio:
                return "echo_lab_status_transcribing"
            case .extractingSentences:
                return "echo_lab_status_extracting"
            case .finalizing:
                return "echo_lab_status_finalizing"
            }
        }
    }

    private struct WordPopoverState: Identifiable {
        let id: String
        let sentence: EchoLabSentence
        let token: SentenceWordToken
        var lemma: String
        var gloss: String
        var context: String
        var loadingInsight: Bool
        var errorMessage: String?
    }

    private struct ToastState: Identifiable, Equatable {
        let id = UUID()
        let message: String
        let isError: Bool
    }

    let locale: AppLocale
    let libraryItems: [EchoLabLibraryItem]
    let recentRuns: [EchoLabRun]
    let knotBridge: EchoLabKnotBridge
    let onSaveRun: (EchoLabRun) -> Void
    let onSaveSentenceToLibrary: (EchoLabSentence) -> Void
    let onDeleteLibraryItem: (String) -> Void

    @State private var mode: SourceMode = .text
    @State private var topic = "Business and work"
    @State private var sentenceCount = 20
    @State private var cefr: EchoLabCEFR = .a2

    @State private var textInput = ""
    @State private var urlInput = ""
    @State private var selectedAudioURL: URL?
    @State private var selectedAudioName = ""
    @State private var showAudioPicker = false

    @State private var loading = false
    @State private var generateTask: Task<Void, Never>?
    @State private var generationStage: GenerationStage?
    @State private var errorMessage: String?
    @State private var transcriptPreview = ""
    @State private var latestSentences: [EchoLabSentence] = []
    @State private var latestAudioSourceURL: URL?

    @State private var revealedTranslations: Set<String> = []

    @State private var loopCount = 3
    @State private var playbackRate = 1.0
    @State private var shadowingMode = true
    @State private var practiceControlsExpanded = false

    @State private var wordPopoverState: WordPopoverState?
    @State private var insightTask: Task<Void, Never>?
    @State private var wordInsightCache: [String: EchoLabWordInsight] = [:]
    @State private var addedKnotLemmas: Set<String> = []
    @State private var lastTappedWordBySentenceID: [String: String] = [:]
    @State private var toast: ToastState?

    @StateObject private var playback = EchoLabPlaybackCoordinator()
    @StateObject private var wordPreviewSpeaker = EchoLabWordPreviewSpeaker()
    @FocusState private var focusedField: InputField?

    private var sentenceCountOptions: [Int] { [5, 10, 20, 30] }
    private var loopCountOptions: [Int] { [0, 2, 3, 5] }
    private var playbackRateOptions: [Double] { [0.45, 0.6, 0.75, 0.9, 1.0] }
    private var cleanedGeneratedSentences: [EchoLabSentence] {
        latestSentences.compactMap { $0.normalizedForLearning() }
    }
    private var cleanedLibraryItems: [EchoLabLibraryItem] {
        libraryItems.compactMap { item in
            guard let cleaned = item.sentence.normalizedForLearning() else { return nil }
            var updated = item
            updated.sentence = cleaned
            return updated
        }
    }
    private var shouldShowPracticeBar: Bool {
        !cleanedGeneratedSentences.isEmpty || playback.playingSentenceID != nil
    }

    private var audioImportTypes: [UTType] {
        ["wav", "mp3", "m4a"].compactMap { UTType(filenameExtension: $0) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                workspaceCard

                if !transcriptPreview.isEmpty {
                    transcriptCard
                }

                sentenceDeckCard(
                    title: I18n.t(locale, "echo_lab_results_title"),
                    emptyText: I18n.t(locale, "echo_lab_results_empty"),
                    rows: cleanedGeneratedSentences.map { .generated($0) }
                )

                sentenceDeckCard(
                    title: I18n.t(locale, "echo_lab_library_title"),
                    emptyText: I18n.t(locale, "echo_lab_library_empty"),
                    rows: cleanedLibraryItems.map { .library($0) }
                )

                recentRunsCard
            }
            .padding(.bottom, shouldShowPracticeBar ? 84 : 12)
        }
        .scrollDismissesKeyboard(.interactively)
        .gesture(
            TapGesture().onEnded { dismissKeyboard() },
            including: .gesture
        )
        .fileImporter(
            isPresented: $showAudioPicker,
            allowedContentTypes: audioImportTypes
        ) { result in
            handleAudioImport(result: result)
        }
        .safeAreaInset(edge: .bottom) {
            if shouldShowPracticeBar {
                practicePlayerDock
                    .padding(.horizontal, 2)
                    .padding(.vertical, 6)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .overlay(alignment: .top) {
            if let toast {
                Text(toast.message)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(toast.isError ? .red : AppTheme.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .liquidPill(cornerRadius: 10)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.26, dampingFraction: 0.84), value: toast?.id)
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: shouldShowPracticeBar)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    dismissKeyboard()
                }
            }
        }
        .onDisappear {
            generateTask?.cancel()
            generateTask = nil
            insightTask?.cancel()
            wordPreviewSpeaker.stop()
            playback.stop()
        }
        .onChange(of: mode) { _, _ in
            dismissKeyboard()
        }
    }

    private var workspaceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(I18n.t(locale, "echo_lab_input_title"))
                .font(.headline)

            Picker(I18n.t(locale, "echo_lab_source"), selection: $mode) {
                Text(I18n.t(locale, "echo_lab_source_text")).tag(SourceMode.text)
                Text(I18n.t(locale, "echo_lab_source_url")).tag(SourceMode.url)
                Text(I18n.t(locale, "echo_lab_source_audio")).tag(SourceMode.audio)
            }
            .pickerStyle(.segmented)

            switch mode {
            case .text:
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Source text")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                        Spacer()
                        Button {
                            pasteFromClipboard(into: &textInput)
                        } label: {
                            Label("Paste", systemImage: "doc.on.clipboard")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .liquidPill(cornerRadius: 8)
                        }
                        .buttonStyle(.plain)
                    }
                    TextEditor(text: $textInput)
                        .frame(minHeight: 140)
                        .padding(8)
                        .background(AppTheme.cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(AppTheme.glassStrokeSoft, lineWidth: 1)
                        )
                        .focused($focusedField, equals: .text)
                    Text(I18n.t(locale, "echo_lab_text_hint"))
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            case .url:
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        TextField("https://", text: $urlInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .keyboardType(.URL)
                            .focused($focusedField, equals: .url)
                        Button {
                            pasteFromClipboard(into: &urlInput)
                        } label: {
                            Image(systemName: "doc.on.clipboard")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.textSecondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Paste URL")
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .liquidPill(cornerRadius: 10)
                    Text(I18n.t(locale, "echo_lab_url_hint"))
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            case .audio:
                VStack(alignment: .leading, spacing: 8) {
                    Button {
                        showAudioPicker = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "waveform")
                            Text(selectedAudioName.isEmpty ? I18n.t(locale, "echo_lab_pick_audio") : selectedAudioName)
                                .lineLimit(1)
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 11)
                        .liquidPill(cornerRadius: 10)
                    }
                    .buttonStyle(.plain)

                    Text(I18n.t(locale, "echo_lab_audio_hint"))
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            Divider().opacity(0.35)

            HStack(spacing: 8) {
                menuPill(title: I18n.t(locale, "echo_lab_cefr"), value: cefr.rawValue) {
                    ForEach(EchoLabCEFR.allCases, id: \.self) { level in
                        Button(level.rawValue) { cefr = level }
                    }
                }
                menuPill(title: I18n.t(locale, "echo_lab_count"), value: "\(sentenceCount)") {
                    ForEach(sentenceCountOptions, id: \.self) { count in
                        Button("\(count)") { sentenceCount = count }
                    }
                }
            }

            TextField(I18n.t(locale, "echo_lab_topic_placeholder"), text: $topic)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .liquidPill(cornerRadius: 10)
                .focused($focusedField, equals: .topic)

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let generationStage {
                generationStatusRow(stage: generationStage)
            }

            Button {
                guard generateTask == nil else { return }
                generateTask = Task {
                    await generateSentences()
                    await MainActor.run {
                        generateTask = nil
                    }
                }
            } label: {
                HStack(spacing: 9) {
                    if loading {
                        ProgressView()
                            .tint(.white)
                    }
                    Text(loading ? I18n.t(locale, "echo_lab_generating") : I18n.t(locale, "echo_lab_generate"))
                        .font(.subheadline.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .foregroundStyle(.white)
                .background(AppTheme.orange, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(SpringyButtonStyle(pressScale: 0.96))
            .disabled(loading || generateTask != nil)
        }
        .flatCard()
    }

    @ViewBuilder
    private func generationStatusRow(stage: GenerationStage) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(I18n.t(locale, "echo_lab_status_title"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer(minLength: 8)
                Text(I18n.t(locale, stage.labelKey))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            ProgressView(value: stage.progress, total: 1.0)
                .tint(AppTheme.orange)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(AppTheme.cardBackground.opacity(0.92))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(AppTheme.glassStrokeSoft, lineWidth: 1)
        )
        .transition(.opacity)
    }

    private var transcriptCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(I18n.t(locale, "echo_lab_transcript_preview"))
                .font(.headline)
            Text(transcriptPreview)
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
                .lineLimit(4)
                .textSelection(.enabled)
        }
        .flatCard()
    }

    private var practicePlayerDock: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: playback.playingSentenceID == nil ? "waveform" : "waveform.circle.fill")
                    Text(I18n.t(locale, "echo_lab_practice_title"))
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)

                Spacer(minLength: 6)

                if playback.playingSentenceID != nil {
                    Button {
                        playback.stop()
                    } label: {
                        Label("Stop", systemImage: "stop.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .liquidPill(cornerRadius: 10)
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        practiceControlsExpanded.toggle()
                    }
                } label: {
                    Image(systemName: practiceControlsExpanded ? "chevron.down" : "slider.horizontal.3")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .liquidPill(cornerRadius: 10)
                }
                .buttonStyle(.plain)
            }

            if practiceControlsExpanded {
                HStack(spacing: 8) {
                    menuPill(title: I18n.t(locale, "echo_lab_loop"), value: loopLabel(loopCount)) {
                        ForEach(loopCountOptions, id: \.self) { count in
                            Button(loopLabel(count)) { loopCount = count }
                        }
                    }
                    menuPill(title: I18n.t(locale, "echo_lab_speed"), value: speedLabel(playbackRate)) {
                        ForEach(playbackRateOptions, id: \.self) { rate in
                            let label = speedLabel(rate)
                            Button(label) { playbackRate = rate }
                        }
                    }
                }

                Toggle(I18n.t(locale, "echo_lab_shadowing"), isOn: $shadowingMode)
                    .tint(AppTheme.orange)

                if let playbackInfo = playback.infoMessage {
                    Text(playbackInfo)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let playbackError = playback.lastError {
                    Text(playbackError)
                        .font(.caption2)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(AppTheme.glassStrokeSoft, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
    }

    private func loopLabel(_ count: Int) -> String {
        count <= 0 ? "Off" : "x\(count)"
    }

    private func speedLabel(_ rate: Double) -> String {
        rate == 1.0 ? "1.0x" : String(format: "%.2fx", rate)
    }

    private var recentRunsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(I18n.t(locale, "echo_lab_recent_runs"))
                .font(.headline)
            if recentRuns.isEmpty {
                Text(I18n.t(locale, "echo_lab_recent_runs_empty"))
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            } else {
                ForEach(recentRuns.prefix(5)) { run in
                    HStack(alignment: .top, spacing: 8) {
                        Text("•")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppTheme.textSecondary)
                            .padding(.top, 1)
                        Text("\(run.request.sourceKind.rawValue.uppercased()) · \(run.request.cefr.rawValue) · \(run.request.topic) · \(run.sentences.count)")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .flatCard()
    }

    private enum SentenceDeckRow: Identifiable {
        case generated(EchoLabSentence)
        case library(EchoLabLibraryItem)

        var id: String {
            switch self {
            case .generated(let sentence):
                return "generated-\(sentence.id)"
            case .library(let item):
                return "library-\(item.id)"
            }
        }

        var sentence: EchoLabSentence {
            switch self {
            case .generated(let sentence):
                return sentence
            case .library(let item):
                return item.sentence
            }
        }

        var isLibrary: Bool {
            if case .library = self { return true }
            return false
        }
    }

    private func sentenceDeckCard(title: String, emptyText: String, rows: [SentenceDeckRow]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)

            if rows.isEmpty {
                Text(emptyText)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            } else {
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { offset, row in
                        sentenceCard(row: row, index: offset + 1)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
            }
        }
        .flatCard()
    }

    private func sentenceCard(row: SentenceDeckRow, index: Int) -> some View {
        let sentence = row.sentence
        let parts = SentenceWordTokenizer.displayParts(in: sentence.dutch)
        return VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .center, spacing: 8) {
                Text("\(index)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .background(
                        Circle().fill(AppTheme.orange)
                    )
                HStack(spacing: 6) {
                    chipLabel(sentence.cefr.rawValue)
                    chipLabel(sentence.topic)
                    if sentence.clipStartSec != nil, sentence.clipEndSec != nil {
                        chipLabel("Clip")
                    }
                }
                Spacer(minLength: 4)
                Button {
                    toggleTranslation(for: sentence.id)
                } label: {
                    Image(systemName: revealedTranslations.contains(sentence.id) ? "character.bubble.fill" : "character.bubble")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .liquidPill(cornerRadius: 10)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(revealedTranslations.contains(sentence.id) ? "Hide translation" : "Show translation")
            }

            interactiveSentence(
                parts,
                sentence: sentence,
                selectedWord: lastTappedWordBySentenceID[sentence.id]
            )

            Text(I18n.t(locale, "echo_lab_word_tap_hint"))
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)

            if revealedTranslations.contains(sentence.id) {
                Text(sentence.english)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(AppTheme.cardBackground.opacity(0.72))
                    )
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Button {
                        play(sentence)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: playback.playingSentenceID == sentence.id ? "stop.fill" : "play.fill")
                            Text(I18n.t(locale, playback.playingSentenceID == sentence.id ? "echo_lab_stop" : "echo_lab_play"))
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .liquidPill(cornerRadius: 10)
                    }
                    .buttonStyle(.plain)

                    if row.isLibrary {
                        if case .library(let item) = row {
                            Button(role: .destructive) {
                                onDeleteLibraryItem(item.id)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.red)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .liquidPill(cornerRadius: 10)
                            }
                            .buttonStyle(.plain)
                        }
                    } else {
                        Button {
                            onSaveSentenceToLibrary(sentence)
                            showToast(I18n.t(locale, isInLibrary(sentence) ? "echo_lab_saved" : "echo_lab_save"), isError: false)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: isInLibrary(sentence) ? "checkmark.circle.fill" : "plus.circle")
                                Text(I18n.t(locale, isInLibrary(sentence) ? "echo_lab_saved" : "echo_lab_save"))
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .liquidPill(cornerRadius: 10)
                        }
                        .buttonStyle(.plain)
                        .disabled(isInLibrary(sentence))
                    }
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AppTheme.cardBackground.opacity(0.7))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(AppTheme.glassStrokeSoft, lineWidth: 1)
        )
        .animation(.spring(response: 0.26, dampingFraction: 0.84), value: revealedTranslations)
    }

    private func interactiveSentence(
        _ parts: [SentenceDisplayPart],
        sentence: EchoLabSentence,
        selectedWord: String?
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            WrappingWordLayout(spacing: 0, rowSpacing: 6) {
                ForEach(parts) { part in
                    switch part {
                    case .separator(let id, let text):
                        Text(text)
                            .id(id)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                    case .word(let token):
                        Button {
                            tapWord(token, in: sentence)
                        } label: {
                            Text(token.surface)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .padding(.horizontal, 2)
                                .padding(.vertical, 1)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(
                                            (selectedWord == token.surface ? AppTheme.orange.opacity(0.28) : Color.clear)
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .popover(
                            isPresented: wordPopoverBinding(sentenceID: sentence.id, tokenID: token.id),
                            attachmentAnchor: .rect(.bounds),
                            arrowEdge: .bottom
                        ) {
                            wordPopoverContent(sentenceID: sentence.id, tokenID: token.id)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func chipLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(AppTheme.textSecondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .liquidPill(cornerRadius: 8)
    }

    @ViewBuilder
    private func menuPill<MenuContent: View>(title: String, value: String, @ViewBuilder menu: () -> MenuContent) -> some View {
        Menu {
            menu()
        } label: {
            HStack(spacing: 6) {
                Text("\(title): \(value)")
                    .font(.caption.weight(.semibold))
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
            }
            .foregroundStyle(AppTheme.textPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .liquidPill(cornerRadius: 10)
        }
        .buttonStyle(.plain)
    }

    private func pasteFromClipboard(into value: inout String) {
#if canImport(UIKit)
        if let pasted = UIPasteboard.general.string?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !pasted.isEmpty {
            value = pasted
        }
#endif
    }

    private func dismissKeyboard() {
        focusedField = nil
#if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
#endif
    }

    private func toggleTranslation(for sentenceID: String) {
        if revealedTranslations.contains(sentenceID) {
            revealedTranslations.remove(sentenceID)
        } else {
            revealedTranslations.insert(sentenceID)
        }
    }

    private func tapWord(_ token: SentenceWordToken, in sentence: EchoLabSentence) {
        insightTask?.cancel()
        wordPreviewSpeaker.speak(word: token.surface, rate: 0.42)
        lastTappedWordBySentenceID[sentence.id] = token.surface
        let fallbackLemma = token.surface
            .lowercased()
            .trimmingCharacters(in: CharacterSet(charactersIn: "'-. ").union(.whitespacesAndNewlines))
        let popoverID = "\(sentence.id)|\(token.id)"

        let cacheKey = wordInsightCacheKey(word: token.surface)
        if let cached = wordInsightCache[cacheKey] {
            wordPopoverState = WordPopoverState(
                id: popoverID,
                sentence: sentence,
                token: token,
                lemma: cached.lemma,
                gloss: cached.englishGloss,
                context: cached.contextExample,
                loadingInsight: false,
                errorMessage: nil
            )
            return
        }

        wordPopoverState = WordPopoverState(
            id: popoverID,
            sentence: sentence,
            token: token,
            lemma: fallbackLemma.isEmpty ? token.surface.lowercased() : fallbackLemma,
            gloss: sentence.english,
            context: sentence.dutch,
            loadingInsight: true,
            errorMessage: nil
        )

        guard EchoLabAIService.canCallOpenRouter() else {
            if var current = wordPopoverState {
                current.loadingInsight = false
                current.errorMessage = "Translation service unavailable in this build."
                wordPopoverState = current
            }
            return
        }

        insightTask = Task {
            let insight = await fetchWordInsightWithTimeout(
                word: token.surface,
                sentence: sentence,
                timeoutSeconds: 2
            )
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard var current = wordPopoverState,
                      current.id == popoverID,
                      current.sentence.id == sentence.id else { return }

                if let insight {
                    wordInsightCache[cacheKey] = insight
                    current.lemma = insight.lemma
                    current.gloss = insight.englishGloss
                    current.context = insight.contextExample
                    current.errorMessage = nil
                } else {
                    current.errorMessage = "Could not fetch translation. You can still add this knot."
                }
                current.loadingInsight = false
                wordPopoverState = current
            }
        }
    }

    private func wordInsightCacheKey(word: String) -> String {
        let normalizedWord = word.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return normalizedWord
    }

    private func fetchWordInsightWithTimeout(
        word: String,
        sentence: EchoLabSentence,
        timeoutSeconds: UInt64
    ) async -> EchoLabWordInsight? {
        enum InsightTimeoutError: Error { case timedOut }

        do {
            return try await withThrowingTaskGroup(of: EchoLabWordInsight.self) { group in
                group.addTask {
                    try await EchoLabAIService.wordInsight(
                        word: word,
                        sentence: sentence.dutch,
                        sentenceEnglish: sentence.english
                    )
                }
                group.addTask {
                    try await Task.sleep(nanoseconds: timeoutSeconds * 1_000_000_000)
                    throw InsightTimeoutError.timedOut
                }
                guard let result = try await group.next() else {
                    throw InsightTimeoutError.timedOut
                }
                group.cancelAll()
                return result
            }
        } catch {
            return nil
        }
    }

    private func addWordFromPopover() {
        guard let current = wordPopoverState else { return }
        let lemma = current.lemma
            .lowercased()
            .trimmingCharacters(in: CharacterSet(charactersIn: "'-. ").union(.whitespacesAndNewlines))
        let gloss = current.gloss.trimmingCharacters(in: .whitespacesAndNewlines)
        let context = current.context.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !lemma.isEmpty else {
            showToast("Word form is required.", isError: true)
            return
        }
        guard !gloss.isEmpty else {
            showToast("English meaning is required.", isError: true)
            return
        }

        if addedKnotLemmas.contains(lemma) || knotBridge.hasKnot(lemma) {
            showToast("This knot already exists.", isError: true)
            wordPopoverState = nil
            return
        }

        let didSave = knotBridge.addKnot(
            current.sentence.id,
            current.token.surface,
            lemma,
            gloss,
            context.isEmpty ? current.sentence.dutch : context
        )

        if didSave {
            addedKnotLemmas.insert(lemma)
            wordPopoverState = nil
            showToast(I18n.t(locale, "echo_lab_knot_saved"), isError: false)
        } else {
            showToast("Could not add this knot right now.", isError: true)
        }
    }

    private func wordPopoverBinding(sentenceID: String, tokenID: String) -> Binding<Bool> {
        Binding(
            get: {
                guard let current = wordPopoverState else { return false }
                return current.sentence.id == sentenceID && current.token.id == tokenID
            },
            set: { isShown in
                if !isShown,
                   let current = wordPopoverState,
                   current.sentence.id == sentenceID,
                   current.token.id == tokenID {
                    wordPopoverState = nil
                }
            }
        )
    }

    @ViewBuilder
    private func wordPopoverContent(sentenceID: String, tokenID: String) -> some View {
        if let current = wordPopoverState,
           current.sentence.id == sentenceID,
           current.token.id == tokenID {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 8) {
                    Text(current.token.surface)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    if current.loadingInsight {
                        ProgressView()
                            .tint(AppTheme.orange)
                            .scaleEffect(0.8)
                    }
                }

                Text(current.gloss)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Lemma: \(current.lemma)")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)

                if let error = current.errorMessage {
                    Text(error)
                        .font(.caption2)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button {
                    addWordFromPopover()
                } label: {
                    Text(I18n.t(locale, "echo_lab_add_to_knots"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(AppTheme.orange, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(SpringyButtonStyle(pressScale: 0.96))
                .disabled(current.loadingInsight)
            }
            .padding(12)
            .frame(width: 240, alignment: .leading)
        }
    }

    private func showToast(_ message: String, isError: Bool) {
        toast = ToastState(message: message, isError: isError)
        let captured = toast
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            if toast == captured {
                toast = nil
            }
        }
    }

    private func generateSentences() async {
        if Task.isCancelled { return }
        dismissKeyboard()
        loading = true
        generationStage = .preparing
        errorMessage = nil
        playback.stop()
        defer {
            loading = false
            generationStage = nil
        }

        do {
            let sentences: [EchoLabSentence]

            switch mode {
            case .text:
                generationStage = .extractingSentences
                sentences = try await EchoLabAIService.mineFromText(
                    sourceText: textInput,
                    sentenceCount: sentenceCount,
                    cefr: cefr,
                    topic: topic
                )
                transcriptPreview = ""
                latestAudioSourceURL = nil
            case .url:
                generationStage = .scrapingWebsite
                let articleText = try await EchoLabAIService.fetchArticleTextForURL(urlString: urlInput)
                generationStage = .extractingSentences
                sentences = try await EchoLabAIService.mineFromText(
                    sourceText: articleText,
                    sentenceCount: sentenceCount,
                    cefr: cefr,
                    topic: topic
                )
                transcriptPreview = ""
                latestAudioSourceURL = nil
            case .audio:
                guard let selectedAudioURL else {
                    throw EchoLabServiceError(code: .invalidInput, message: I18n.t(locale, "echo_lab_pick_audio_required"))
                }
                generationStage = .transcribingAudio
                let transcript = try await EchoLabAIService.transcribeAudio(fileURL: selectedAudioURL)
                transcriptPreview = transcript.transcript
                latestAudioSourceURL = selectedAudioURL
                generationStage = .extractingSentences
                sentences = try await EchoLabAIService.extractLearningSentencesFromTranscript(
                    transcript,
                    sentenceCount: sentenceCount,
                    cefr: cefr,
                    topic: topic
                )
            }

            generationStage = .finalizing
            let cleanedSentences = sentences.compactMap { $0.normalizedForLearning() }
            latestSentences = cleanedSentences
            revealedTranslations = Set(cleanedSentences.map(\.id))
            lastTappedWordBySentenceID = [:]
            wordPopoverState = nil

            if cleanedSentences.isEmpty {
                errorMessage = "No usable sentences were returned. Try a different source or topic."
            } else {
                let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
                let run = EchoLabRun(
                    id: UUID().uuidString,
                    request: EchoLabRequest(
                        sourceKind: mappedSourceKind(mode),
                        sentenceCount: sentenceCount,
                        cefr: cefr,
                        topic: topic,
                        createdAt: nowMs
                    ),
                    sentences: cleanedSentences,
                    createdAt: nowMs
                )
                onSaveRun(run)
            }
        } catch is CancellationError {
            // Screen/navigation cancel should not show an error state.
        } catch let error as EchoLabServiceError {
            errorMessage = error.message
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func mappedSourceKind(_ mode: SourceMode) -> EchoLabSourceKind {
        switch mode {
        case .text:
            return .text
        case .url:
            return .url
        case .audio:
            return .audio
        }
    }

    private func isInLibrary(_ sentence: EchoLabSentence) -> Bool {
        libraryItems.contains { $0.sentence.fingerprint == sentence.fingerprint }
    }

    private func play(_ sentence: EchoLabSentence) {
        let clip: EchoLabPlaybackCoordinator.ClipRange?
        if let sourceURL = latestAudioSourceURL,
           let start = sentence.clipStartSec,
           let end = sentence.clipEndSec {
            clip = .init(fileURL: sourceURL, startSec: start, endSec: end)
        } else {
            clip = nil
        }

        let effectiveLoopCount = loopCount <= 0 ? 1 : loopCount
        playback.play(
            sentenceID: sentence.id,
            dutchText: sentence.dutch,
            clip: clip,
            loopCount: effectiveLoopCount,
            playbackRate: playbackRate,
            shadowingMode: shadowingMode
        )
    }

    private func handleAudioImport(result: Result<URL, Error>) {
        switch result {
        case .failure(let error):
            errorMessage = "Audio selection failed: \(error.localizedDescription)"
        case .success(let url):
            do {
                let copied = try copyAudioToTemporaryFolder(from: url)
                selectedAudioURL = copied
                selectedAudioName = copied.lastPathComponent
                errorMessage = nil
            } catch {
                errorMessage = "Could not import audio file: \(error.localizedDescription)"
            }
        }
    }

    private func copyAudioToTemporaryFolder(from sourceURL: URL) throws -> URL {
        let didStart = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if didStart {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        let fileManager = FileManager.default
        let tempDir = fileManager.temporaryDirectory.appendingPathComponent("echo-lab-audio", isDirectory: true)
        if !fileManager.fileExists(atPath: tempDir.path) {
            try fileManager.createDirectory(at: tempDir, withIntermediateDirectories: true)
        }

        let inferredExt = (try? sourceURL.resourceValues(forKeys: [.contentTypeKey]))?
            .contentType?
            .preferredFilenameExtension
        let ext = sourceURL.pathExtension.isEmpty
            ? (inferredExt ?? "m4a")
            : sourceURL.pathExtension
        let destination = tempDir.appendingPathComponent("\(UUID().uuidString).\(ext)")
        try fileManager.copyItem(at: sourceURL, to: destination)
        return destination
    }
}

private struct SentenceWordToken: Identifiable, Equatable {
    let id: String
    let surface: String
    let lemma: String
}

private enum SentenceDisplayPart: Identifiable, Equatable {
    case word(SentenceWordToken)
    case separator(id: String, text: String)

    var id: String {
        switch self {
        case .word(let token):
            return "word-\(token.id)"
        case .separator(let id, _):
            return "sep-\(id)"
        }
    }
}

private final class SentenceDisplayPartsBox: NSObject {
    let parts: [SentenceDisplayPart]

    init(parts: [SentenceDisplayPart]) {
        self.parts = parts
    }
}

private enum SentenceWordTokenizer {
    private static let displayPartsCache = NSCache<NSString, SentenceDisplayPartsBox>()

    static func displayParts(in sentence: String) -> [SentenceDisplayPart] {
        let cleaned = normalized(sentence)
        guard !cleaned.isEmpty else { return [] }

        let cacheKey = cleaned as NSString
        if let cached = displayPartsCache.object(forKey: cacheKey) {
            return cached.parts
        }

        let wordTokens = tokensWithRanges(in: cleaned)
        let parts: [SentenceDisplayPart]
        if wordTokens.isEmpty {
            parts = [.separator(id: "sep-0", text: cleaned)]
        } else {
            var builtParts: [SentenceDisplayPart] = []
            var cursor = cleaned.startIndex

            for item in wordTokens {
                if cursor < item.range.lowerBound {
                    let separator = String(cleaned[cursor..<item.range.lowerBound])
                    if !separator.isEmpty {
                        let offset = cursor.utf16Offset(in: cleaned)
                        builtParts.append(.separator(id: "\(offset)", text: separator))
                    }
                }
                builtParts.append(.word(item.token))
                cursor = item.range.upperBound
            }

            if cursor < cleaned.endIndex {
                let trailing = String(cleaned[cursor..<cleaned.endIndex])
                if !trailing.isEmpty {
                    let offset = cursor.utf16Offset(in: cleaned)
                    builtParts.append(.separator(id: "\(offset)", text: trailing))
                }
            }

            parts = builtParts
        }

        displayPartsCache.setObject(SentenceDisplayPartsBox(parts: parts), forKey: cacheKey)
        return parts
    }

    static func tokens(in sentence: String) -> [SentenceWordToken] {
        tokensWithRanges(in: normalized(sentence)).map(\.token)
    }

    private static func normalized(_ sentence: String) -> String {
        var cleaned = sentence
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "`", with: "'")
            .replacingOccurrences(of: "“", with: "\"")
            .replacingOccurrences(of: "”", with: "\"")
            .replacingOccurrences(of: "…", with: "...")
        cleaned = cleaned.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func tokensWithRanges(in cleaned: String) -> [(range: Range<String.Index>, token: SentenceWordToken)] {
        guard !cleaned.isEmpty else { return [] }
        let range = cleaned.startIndex..<cleaned.endIndex
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = cleaned

        var result: [(range: Range<String.Index>, token: SentenceWordToken)] = []
        tokenizer.enumerateTokens(in: range) { tokenRange, _ in
            let token = String(cleaned[tokenRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !token.isEmpty, token.contains(where: \.isLetter) else {
                return true
            }
            let lemma = token
                .lowercased()
                .replacingOccurrences(of: "^[^\\p{L}]+|[^\\p{L}]+$", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !lemma.isEmpty else { return true }
            let wordToken = SentenceWordToken(
                id: "\(tokenRange.lowerBound.utf16Offset(in: cleaned))-\(lemma)",
                surface: token,
                lemma: lemma
            )
            result.append((range: tokenRange, token: wordToken))
            return true
        }

        return result
    }
}

private struct WrappingWordLayout<Content: View>: View {
    @ViewBuilder let content: Content
    let spacing: CGFloat
    let rowSpacing: CGFloat

    init(spacing: CGFloat = 6, rowSpacing: CGFloat = 6, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.rowSpacing = rowSpacing
        self.content = content()
    }

    var body: some View {
        WrappingWordLayoutEngine(spacing: spacing, rowSpacing: rowSpacing) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct WrappingWordLayoutEngine: Layout {
    let spacing: CGFloat
    let rowSpacing: CGFloat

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

        return CGSize(width: proposal.width ?? usedWidth, height: y)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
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

@MainActor
private final class EchoLabWordPreviewSpeaker: NSObject, ObservableObject, @preconcurrency AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private lazy var cachedPreferredDutchVoice = selectPreferredDutchVoice()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(word: String, rate: Float) {
        let cleaned = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        stop()
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
        } catch {
            return
        }

        let utterance = AVSpeechUtterance(string: cleaned)
        utterance.voice = preferredDutchVoice()
        utterance.rate = max(0.22, min(0.38, rate))
        utterance.pitchMultiplier = 1.0
        synthesizer.speak(utterance)
    }

    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: [.notifyOthersOnDeactivation])
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: [.notifyOthersOnDeactivation])
    }

    private func preferredDutchVoice() -> AVSpeechSynthesisVoice? {
        cachedPreferredDutchVoice
    }

    private func selectPreferredDutchVoice() -> AVSpeechSynthesisVoice? {
        let dutchVoices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("nl") }
        guard !dutchVoices.isEmpty else { return AVSpeechSynthesisVoice(language: "nl-NL") }
        return dutchVoices.max(by: { rank(for: $0) < rank(for: $1) })
    }

    private func rank(for voice: AVSpeechSynthesisVoice) -> Int {
        var score = 0
        if voice.language == "nl-NL" {
            score += 100
        } else if voice.language.hasPrefix("nl") {
            score += 80
        }

        switch voice.quality {
        case .premium:
            score += 40
        case .enhanced:
            score += 20
        default:
            break
        }

        if voice.name.localizedCaseInsensitiveContains("Siri") {
            score += 8
        }
        return score
    }
}

@MainActor
private final class EchoLabPlaybackCoordinator: NSObject, ObservableObject, @preconcurrency AVSpeechSynthesizerDelegate {
    struct ClipRange {
        let fileURL: URL
        let startSec: Double
        let endSec: Double
    }

    @Published var playingSentenceID: String?
    @Published var lastError: String?
    @Published var infoMessage: String?

    private let synthesizer = AVSpeechSynthesizer()
    private lazy var cachedPreferredDutchVoice = selectPreferredDutchVoice()
    private var audioPlayer: AVAudioPlayer?
    private var clipStopTask: DispatchWorkItem?
    private var queuedUtterances: [AVSpeechUtterance] = []
    private var generatedAudioCache: [String: URL] = [:]
    private var generationTask: Task<Void, Never>?
    private var currentPlayToken: UUID?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func stop() {
        generationTask?.cancel()
        generationTask = nil
        currentPlayToken = nil
        clipStopTask?.cancel()
        clipStopTask = nil
        audioPlayer?.stop()
        audioPlayer = nil
        queuedUtterances = []
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        deactivateAudioSessionIfPossible()
        playingSentenceID = nil
        infoMessage = nil
    }

    func play(
        sentenceID: String,
        dutchText: String,
        clip: ClipRange?,
        loopCount: Int,
        playbackRate: Double,
        shadowingMode: Bool
    ) {
        lastError = nil
        infoMessage = nil

        if playingSentenceID == sentenceID {
            stop()
            return
        }

        stop()
        playingSentenceID = sentenceID
        let loops = max(1, min(5, loopCount))

        if let clip {
            infoMessage = "Playing original source clip."
            playFileSegment(
                sentenceID: sentenceID,
                fileURL: clip.fileURL,
                startSec: clip.startSec,
                endSec: clip.endSec,
                remainingLoops: loops,
                playbackRate: playbackRate,
                shadowingMode: shadowingMode,
                fallbackText: dutchText
            )
            return
        }

        let cacheKey = "\(sentenceID)-\(playbackRate)"
        if let cached = generatedAudioCache[cacheKey] {
            infoMessage = "Playing generated natural Dutch audio."
            playFileSegment(
                sentenceID: sentenceID,
                fileURL: cached,
                startSec: 0,
                endSec: nil,
                remainingLoops: loops,
                playbackRate: playbackRate,
                shadowingMode: shadowingMode,
                fallbackText: dutchText
            )
            return
        }

        let token = UUID()
        currentPlayToken = token
        infoMessage = "Generating natural Dutch audio..."
        generationTask = Task { [weak self] in
            guard let self else { return }
            do {
                let generated = try await EchoLabAIService.synthesizeDutchAudio(text: dutchText, speed: playbackRate)
                guard !Task.isCancelled else { return }
                let fileURL = try self.persistGeneratedAudio(data: generated.data, fileExtension: generated.fileExtension)
                await MainActor.run {
                    guard self.currentPlayToken == token, self.playingSentenceID == sentenceID else { return }
                    self.generatedAudioCache[cacheKey] = fileURL
                    self.infoMessage = "Playing generated natural Dutch audio."
                    self.playFileSegment(
                        sentenceID: sentenceID,
                        fileURL: fileURL,
                        startSec: 0,
                        endSec: nil,
                        remainingLoops: loops,
                        playbackRate: playbackRate,
                        shadowingMode: shadowingMode,
                        fallbackText: dutchText
                    )
                }
            } catch {
                await MainActor.run {
                    guard self.currentPlayToken == token, self.playingSentenceID == sentenceID else { return }
                    let reason = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                    if reason.isEmpty {
                        self.lastError = "Natural audio unavailable. Using iOS fallback voice."
                    } else {
                        self.lastError = "Natural audio unavailable (\(reason)). Using iOS fallback voice."
                    }
                    self.infoMessage = nil
                    self.playTTS(
                        sentenceID: sentenceID,
                        dutchText: dutchText,
                        loopCount: loops,
                        playbackRate: playbackRate,
                        shadowingMode: shadowingMode
                    )
                }
            }
        }
    }

    private func playFileSegment(
        sentenceID: String,
        fileURL: URL,
        startSec: Double,
        endSec: Double?,
        remainingLoops: Int,
        playbackRate: Double,
        shadowingMode: Bool,
        fallbackText: String
    ) {
        guard remainingLoops > 0 else {
            playingSentenceID = nil
            deactivateAudioSessionIfPossible()
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)

            let player = try AVAudioPlayer(contentsOf: fileURL)
            player.enableRate = true
            player.rate = Float(max(0.5, min(1.1, playbackRate)))

            let clampedStart = max(0, min(startSec, player.duration))
            player.currentTime = clampedStart
            player.prepareToPlay()
            player.play()
            audioPlayer = player

            let baseDuration: Double
            if let endSec {
                baseDuration = max(0.3, endSec - clampedStart)
            } else {
                baseDuration = max(0.3, player.duration - clampedStart)
            }
            let adjustedDuration = baseDuration / Double(max(player.rate, 0.5))

            let stopTask = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.audioPlayer?.stop()
                self.audioPlayer = nil

                let nextDelay = shadowingMode ? 1.2 : 0.15
                DispatchQueue.main.asyncAfter(deadline: .now() + nextDelay) {
                    self.playFileSegment(
                        sentenceID: sentenceID,
                        fileURL: fileURL,
                        startSec: startSec,
                        endSec: endSec,
                        remainingLoops: remainingLoops - 1,
                        playbackRate: playbackRate,
                        shadowingMode: shadowingMode,
                        fallbackText: fallbackText
                    )
                }
            }

            clipStopTask = stopTask
            DispatchQueue.main.asyncAfter(deadline: .now() + adjustedDuration, execute: stopTask)
        } catch {
            lastError = "Audio clip playback failed. Using iOS fallback voice."
            playTTS(
                sentenceID: sentenceID,
                dutchText: fallbackText,
                loopCount: remainingLoops,
                playbackRate: playbackRate,
                shadowingMode: shadowingMode
            )
        }
    }

    private func persistGeneratedAudio(data: Data, fileExtension: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("echo-lab-generated-audio", isDirectory: true)
        if !FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }

        let fileURL = directory.appendingPathComponent("\(UUID().uuidString).\(fileExtension)")
        try data.write(to: fileURL, options: .atomic)
        return fileURL
    }

    private func playTTS(
        sentenceID: String,
        dutchText: String,
        loopCount: Int,
        playbackRate: Double,
        shadowingMode: Bool
    ) {
        let text = dutchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            playingSentenceID = nil
            return
        }

        do {
            try configureSpeechAudioSession()
        } catch {
            lastError = "Audio session is unavailable. Please check device audio output."
        }

        let voice = preferredDutchVoice() ?? AVSpeechSynthesisVoice(language: "nl-NL")
        if voice == nil {
            lastError = "No Dutch voice is available on this device."
        } else {
            infoMessage = "Using iOS Dutch fallback voice"
        }

        let boundedRate = Float(max(0.45, min(1.0, playbackRate)))
        let normalizedRate = (boundedRate - 0.45) / 0.55
        let ttsRate = 0.20 + normalizedRate * 0.14
        queuedUtterances = (0..<loopCount).map { _ in
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = voice
            utterance.rate = ttsRate
            utterance.pitchMultiplier = 1.0
            utterance.postUtteranceDelay = shadowingMode ? 1.25 : 0.18
            return utterance
        }
        speakNext(sentenceID: sentenceID)
    }

    private func speakNext(sentenceID: String) {
        guard !queuedUtterances.isEmpty else {
            playingSentenceID = nil
            return
        }
        let next = queuedUtterances.removeFirst()
        if playingSentenceID == sentenceID {
            synthesizer.speak(next)
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        guard playingSentenceID != nil else { return }
        if queuedUtterances.isEmpty {
            playingSentenceID = nil
            deactivateAudioSessionIfPossible()
            return
        }
        if let sentenceID = playingSentenceID {
            speakNext(sentenceID: sentenceID)
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        playingSentenceID = nil
        deactivateAudioSessionIfPossible()
    }

    private func configureSpeechAudioSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try session.setActive(true)
    }

    private func deactivateAudioSessionIfPossible() {
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: [.notifyOthersOnDeactivation])
    }

    private func preferredDutchVoice() -> AVSpeechSynthesisVoice? {
        cachedPreferredDutchVoice
    }

    private func selectPreferredDutchVoice() -> AVSpeechSynthesisVoice? {
        let dutchVoices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("nl") }
        guard !dutchVoices.isEmpty else { return nil }
        return dutchVoices.max(by: { rank(for: $0) < rank(for: $1) })
    }

    private func rank(for voice: AVSpeechSynthesisVoice) -> Int {
        var score = 0
        if voice.language == "nl-NL" {
            score += 100
        } else if voice.language.hasPrefix("nl") {
            score += 80
        }

        switch voice.quality {
        case .premium:
            score += 40
        case .enhanced:
            score += 20
        default:
            break
        }

        if voice.name.localizedCaseInsensitiveContains("Siri") {
            score += 8
        }
        return score
    }
}
