import AVFoundation
import Observation

/// Reads words, examples and stories aloud with the system's voices, on the device.
/// Nothing is sent anywhere. Plays in silent mode, like an audiobook.
@MainActor
@Observable
final class Speaker: NSObject {
    static let shared = Speaker()

    /// What is being read: a story's id, or any other key the caller chose.
    private(set) var speakingID: String?
    /// The part of the text being read right now, as UTF-16 offsets into it.
    private(set) var spokenRange: NSRange?
    private(set) var isPaused = false

    /// Slower speech for listening along. Kept on this device.
    var isSlow: Bool = UserDefaults.standard.bool(forKey: "speaker.slow") {
        didSet { UserDefaults.standard.set(isSlow, forKey: "speaker.slow") }
    }

    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
        // Spoken audio that plays in silent mode. The synthesizer activates the session itself
        // when it starts speaking.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
    }

    func isSpeaking(_ id: String) -> Bool { speakingID == id }

    /// Starts reading `text`, replacing anything being read.
    func speak(_ text: String, language: LearningLanguage, id: String, rate: Float? = nil) {
        stop()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = Self.voice(for: language)
        utterance.rate = rate ?? (isSlow ? Self.slowRate : AVSpeechUtteranceDefaultSpeechRate)
        utterance.postUtteranceDelay = 0.1
        speakingID = id
        spokenRange = nil
        isPaused = false
        synthesizer.speak(utterance)
    }

    /// Plays or pauses `text` under `id`; starts it when something else is playing.
    func toggle(_ text: String, language: LearningLanguage, id: String) {
        guard speakingID == id else {
            speak(text, language: language, id: id)
            return
        }
        if isPaused {
            synthesizer.continueSpeaking()
            isPaused = false
        } else {
            synthesizer.pauseSpeaking(at: .word)
            isPaused = true
        }
    }

    func stop() {
        guard speakingID != nil else { return }
        synthesizer.stopSpeaking(at: .immediate)
        finish()
    }

    private func finish() {
        speakingID = nil
        spokenRange = nil
        isPaused = false
        // Off the main thread: deactivating can block for a moment.
        Task.detached { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
    }

    static let slowRate = AVSpeechUtteranceDefaultSpeechRate * 0.75

    /// The best installed voice for the language: premium, then enhanced, then the default.
    static func voice(for language: LearningLanguage) -> AVSpeechSynthesisVoice? {
        let code = language.speechCode
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == code }
        return voices.max { $0.quality.rawValue < $1.quality.rawValue }
            ?? AVSpeechSynthesisVoice(language: code)
    }
}

extension Speaker: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString characterRange: NSRange, utterance: AVSpeechUtterance) {
        Task { @MainActor in self.spokenRange = characterRange }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            // A new utterance may already have started; only the last one ends playback.
            if !synthesizer.isSpeaking { self.finish() }
        }
    }
}

extension LearningLanguage {
    /// The voice language for this learning language.
    var speechCode: String {
        switch self {
        case .dutch: "nl-NL"
        case .spanish: "es-ES"
        case .french: "fr-FR"
        case .german: "de-DE"
        case .japanese: "ja-JP"
        case .korean: "ko-KR"
        case .italian: "it-IT"
        case .portuguese: "pt-PT"
        case .chinese: "zh-CN"
        case .norwegian: "nb-NO"
        case .swedish: "sv-SE"
        case .english: "en-US"
        }
    }
}
