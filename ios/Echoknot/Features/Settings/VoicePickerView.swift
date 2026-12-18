import SwiftUI
import UIKit

/// Picks the voice that reads a language, like picking a ringtone: tapping a voice plays it and,
/// when it's open to the learner, chooses it.
struct VoicePickerView: View {
    let language: LearningLanguage

    @Environment(AccountModel.self) private var account
    @Environment(AIModel.self) private var ai
    @Environment(\.showPaywall) private var showPaywall
    @Environment(\.requestAIConsent) private var requestAIConsent
    private var speaker: Speaker { .shared }

    var body: some View {
        let premium = account.allows(.listen)
        // What actually reads: a natural voice needs Premium and AI.
        let selected = speaker.voiceInUse(for: language)
        Form {
            Section {
                ForEach(language.naturalVoices) { voice in
                    VoiceRow(
                        name: Text(verbatim: voice.name),
                        choice: .natural(voice),
                        isSelected: selected == .natural(voice),
                        isLocked: !premium
                    ) {
                        pick(.natural(voice), premium: premium)
                    }
                }
            } header: {
                HStack(spacing: 6) {
                    GroupTitle("Natural voices")
                    if !premium { PremiumLockBadge() }
                }
            } footer: {
                if !premium {
                    Button("Unlock natural voices") { showPaywall(.listen) }
                        .font(.subheadline.weight(.semibold))
                        .secondaryAction()
                        .buttonBorderShape(.capsule)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 8)
                }
            }
            .listRowBackground(Color.card)

            Section {
                VoiceRow(
                    name: Text(verbatim: UIDevice.current.model),
                    choice: .device,
                    isSelected: selected == .device,
                    isLocked: false
                ) {
                    pick(.device, premium: premium)
                }
            }
            .listRowBackground(Color.card)
        }
        .paperBackground()
            .groupedMargins()
        .navigationTitle("Voice")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { if speaker.speakingID?.hasPrefix("voice-preview:") == true { speaker.stop() } }
    }

    private func pick(_ choice: VoiceChoice, premium: Bool) {
        let previewing = speaker.isSpeaking(Speaker.previewID(choice))
        // A second tap on the voice that's playing stops it, as a ringtone list does.
        if previewing && (!premium || speaker.choice(for: language) == choice) {
            speaker.stop()
        } else {
            speaker.preview(choice, language: language)
        }
        // Without Premium only this device's voice reads, so nothing is saved.
        guard premium else { return }
        withAnimation(FlowMotion.keystroke) { speaker.setChoice(choice, for: language) }
        if choice != .device, !ai.isAllowed { requestAIConsent() }
    }
}

/// A voice: a speaker that fills while it plays, the name, and a check when it's the one reading.
private struct VoiceRow: View {
    let name: Text
    let choice: VoiceChoice
    let isSelected: Bool
    let isLocked: Bool
    let action: () -> Void

    private var speaker: Speaker { .shared }

    var body: some View {
        let playing = speaker.isSpeaking(Speaker.previewID(choice))
        Button(action: action) {
            HStack(spacing: 12) {
                Label {
                    name.foregroundStyle(Color.ink)
                } icon: {
                    Image(systemName: playing ? "speaker.wave.2.fill" : "speaker.wave.2")
                        .foregroundStyle(Color.clay)
                        .contentTransition(.symbolEffect(.replace))
                }
                .labelStyle(.iconColumn)
                Spacer(minLength: 8)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.clay)
                        .transition(.opacity)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue(isLocked ? Text("Premium") : Text(verbatim: ""))
        .accessibilityHint(playing ? Text("Playing") : Text(verbatim: ""))
    }
}
