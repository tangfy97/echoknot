import AVFoundation
import CryptoKit
import Observation

/// Reads words, examples and stories aloud, marking each word as it's read.
///
/// With Premium (and AI allowed), a natural voice reads: Echoknot's server sends the audio and
/// each word's start, and this device keeps them, so a repeat plays at once and offline. Otherwise,
/// or whenever the server can't answer, the device's own voice reads, on the device.
/// Plays in silent mode, like an audiobook.
@MainActor
@Observable
final class Speaker: NSObject {
    static let shared = Speaker()

    /// What is being read: a story's id, or any other key the caller chose.
    private(set) var speakingID: String?
    /// The word being read right now, as UTF-16 offsets into the text.
    private(set) var spokenRange: NSRange?
    private(set) var isPaused = false
    /// A natural voice's reading is on its way for `speakingID`.
    private(set) var isPreparing = false

    /// Slower speech for listening along. Kept on this device.
    private(set) var isSlow: Bool = UserDefaults.standard.bool(forKey: "speaker.slow") {
        didSet { UserDefaults.standard.set(isSlow, forKey: "speaker.slow") }
    }

    /// The chosen voice per language: a natural voice's id or `deviceChoice`. Kept on this device.
    private var choices: [String: String] = UserDefaults.standard.dictionary(forKey: "speaker.voices") as? [String: String] ?? [:] {
        didSet { UserDefaults.standard.set(choices, forKey: "speaker.voices") }
    }
    private static let deviceChoice = "device"

    /// Natural voices. Set at launch; nil in tests and previews, which use the device's voice.
    @ObservationIgnored var naturalVoices: NaturalVoiceSource?

    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var marks: [SpokenAudio.Mark] = []
    @ObservationIgnored private var markTimer: Timer?
    @ObservationIgnored private var loading: Task<Void, Never>?
    /// What the device's voice is reading, to go on from the same word at another speed.
    @ObservationIgnored private var deviceReading: (text: String, language: LearningLanguage, offset: Int, utterance: ObjectIdentifier)?
    /// Waits for the reading to end: true if it was read through.
    @ObservationIgnored private var waiter: CheckedContinuation<Bool, Never>?
    /// Reading was going when a call or alarm cut in, so it goes on afterwards.
    @ObservationIgnored private var wasInterrupted = false

    override init() {
        super.init()
        synthesizer.delegate = self
        // Spoken audio that plays in silent mode. The synthesizer and the player activate the
        // session themselves when they start.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        observeAudioSession()
    }

    func isSpeaking(_ id: String) -> Bool { speakingID == id }

    // MARK: Voices

    /// The voice the learner picked for `language`; a natural one unless they chose otherwise.
    func choice(for language: LearningLanguage) -> VoiceChoice {
        let saved = choices[language.rawValue]
        if saved == Self.deviceChoice { return .device }
        let voices = language.naturalVoices
        return .natural(voices.first { $0.id == saved } ?? voices[0])
    }

    func setChoice(_ choice: VoiceChoice, for language: LearningLanguage) {
        choices[language.rawValue] = choice.naturalVoice?.id ?? Self.deviceChoice
    }

    /// The voice that reads `language` now: the chosen natural voice needs Premium.
    func voiceInUse(for language: LearningLanguage) -> VoiceChoice {
        naturalVoices?.isOpen() == true ? choice(for: language) : .device
    }

    // MARK: Reading

    /// Starts reading `text`, replacing anything being read. `rate` asks for the device voice's
    /// rate; a natural voice plays slower when it's below the default. `trying` reads with that
    /// voice before Premium, as the paywall does: a natural voice from the server when AI is
    /// allowed, else its recording in the app, so what's heard is always that voice.
    func speak(_ text: String, language: LearningLanguage, id: String, rate: Float? = nil, trying: VoiceChoice? = nil) {
        stop()
        speakingID = id
        spokenRange = nil
        isPaused = false
        guard let voice = (trying ?? voiceInUse(for: language)).naturalVoice else {
            speakWithDevice(text, language: language, rate: rate)
            return
        }
        let reading = Reading(text)
        guard let source = naturalVoices, trying != nil ? source.isAllowed() : source.isOpen(),
              !reading.sent.isEmpty, reading.sent.count <= NaturalVoiceSource.maximumLength else {
            fallBack(text, language: language, rate: rate, voice: trying == nil ? nil : voice)
            return
        }
        isPreparing = true
        loading = Task { [weak self] in
            let spoken = try? await source.reading(of: reading.sent, voice: voice)
            guard let self, !Task.isCancelled, self.speakingID == id else { return }
            self.isPreparing = false
            if let spoken, self.play(spoken.audio, marks: spoken.marks.compactMap(reading.range(in: text)), slow: rate.map { $0 < AVSpeechUtteranceDefaultSpeechRate } ?? self.isSlow) { return }
            self.fallBack(text, language: language, rate: rate, voice: trying == nil ? nil : voice)
        }
    }

    /// When a natural reading can't be had: the voice's recording if it's being tried, else the
    /// device's voice.
    private func fallBack(_ text: String, language: LearningLanguage, rate: Float?, voice: NaturalVoice?) {
        if let url = voice?.previewURL, let data = try? Data(contentsOf: url), play(data, marks: [], slow: false) { return }
        speakWithDevice(text, language: language, rate: rate)
    }

    /// Plays or pauses `text` under `id`; starts it when something else is playing.
    func toggle(_ text: String, language: LearningLanguage, id: String) {
        guard speakingID == id else {
            speak(text, language: language, id: id)
            return
        }
        if isPreparing {
            stop()
        } else if isPaused {
            resume()
        } else {
            pause()
        }
    }

    private func pause() {
        guard speakingID != nil, !isPreparing, !isPaused else { return }
        if let player { player.pause() } else { synthesizer.pauseSpeaking(at: .word) }
        isPaused = true
    }

    private func resume() {
        guard speakingID != nil, isPaused else { return }
        if let player { player.play() } else { synthesizer.continueSpeaking() }
        isPaused = false
    }

    /// Changes the reading speed, going on from the word being read.
    func changeSpeed(slow: Bool) {
        isSlow = slow
        if let player {
            player.rate = slow ? Self.slowPlayback : 1
        } else if let reading = deviceReading, !isPreparing, let id = speakingID {
            // An utterance keeps its rate, so the rest of the text becomes a new one.
            let text = reading.text as NSString
            let start = min(spokenRange?.location ?? reading.offset, text.length)
            synthesizer.stopSpeaking(at: .immediate)
            speakingID = id
            isPaused = false
            speakWithDevice(reading.text, language: reading.language, rate: nil, from: start)
        }
    }

    /// Reads `text` and returns once it ends: true if it was read through, false if something
    /// stopped it or took its place.
    func read(_ text: String, language: LearningLanguage, id: String, trying: VoiceChoice? = nil) async -> Bool {
        speak(text, language: language, id: id, trying: trying)
        return await withCheckedContinuation { waiter = $0 }
    }

    /// A call pauses the reading, and it goes on afterwards; unplugged headphones pause it, as any
    /// player does.
    private func observeAudioSession() {
        let center = NotificationCenter.default
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            let options = AVAudioSession.InterruptionOptions(rawValue: note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
            MainActor.assumeIsolated {
                guard let self else { return }
                if type == .began {
                    self.wasInterrupted = self.speakingID != nil && !self.isPaused
                    self.pause()
                } else if self.wasInterrupted {
                    self.wasInterrupted = false
                    if options.contains(.shouldResume) { self.resume() }
                }
            }
        }
        center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init)
            guard reason == .oldDeviceUnavailable else { return }
            MainActor.assumeIsolated { self?.pause() }
        }
    }

    /// Plays `choice` saying the language's preview line: a natural voice from its recording in
    /// the app (no Premium needed to hear it), the device's voice live.
    func preview(_ choice: VoiceChoice, language: LearningLanguage) {
        let id = Self.previewID(choice)
        stop()
        speakingID = id
        if let voice = choice.naturalVoice {
            guard let url = voice.previewURL, let data = try? Data(contentsOf: url), play(data, marks: [], slow: false) else {
                finish()
                return
            }
        } else {
            speakWithDevice(language.voicePreviewLine, language: language, rate: nil)
        }
    }

    static func previewID(_ choice: VoiceChoice) -> String {
        "voice-preview:\(choice.naturalVoice?.id ?? deviceChoice)"
    }

    func stop() {
        guard speakingID != nil else { return }
        loading?.cancel()
        loading = nil
        if let player {
            player.stop()
            player.delegate = nil
            self.player = nil
        }
        synthesizer.stopSpeaking(at: .immediate)
        finish()
    }

    private func finish(readThrough: Bool = false) {
        markTimer?.invalidate()
        markTimer = nil
        marks = []
        player = nil
        speakingID = nil
        spokenRange = nil
        isPaused = false
        isPreparing = false
        deviceReading = nil
        wasInterrupted = false
        // Other apps' sound comes back once nothing more is read; right after a word, the next one
        // may be starting.
        release?.cancel()
        release = Task {
            try? await Task.sleep(for: .seconds(0.8))
            guard !Task.isCancelled, speakingID == nil else { return }
            // Off the main thread: deactivating can block for a moment.
            Task.detached { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
        }
        waiter?.resume(returning: readThrough)
        waiter = nil
    }
    @ObservationIgnored private var release: Task<Void, Never>?

    // MARK: Engines

    private func speakWithDevice(_ text: String, language: LearningLanguage, rate: Float?, from offset: Int = 0) {
        let utterance = AVSpeechUtterance(string: (text as NSString).substring(from: offset))
        deviceReading = (text, language, offset, ObjectIdentifier(utterance))
        utterance.voice = Self.deviceVoice(for: language)
        utterance.rate = rate ?? (isSlow ? Self.slowRate : AVSpeechUtteranceDefaultSpeechRate)
        utterance.postUtteranceDelay = 0.1
        synthesizer.speak(utterance)
    }

    /// Plays MP3 audio, marking `marks` in time. False if the audio won't play.
    private func play(_ audio: Data, marks: [SpokenAudio.Mark], slow: Bool) -> Bool {
        guard let player = try? AVAudioPlayer(data: audio) else { return false }
        player.delegate = self
        player.enableRate = true
        player.rate = slow ? Self.slowPlayback : 1
        player.prepareToPlay()
        guard player.play() else { return false }
        self.player = player
        self.marks = marks
        if !marks.isEmpty {
            let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.updateSpokenRange() }
            }
            RunLoop.main.add(timer, forMode: .common)
            markTimer = timer
        }
        return true
    }

    private func updateSpokenRange() {
        guard let player else { return }
        let now = player.currentTime
        let current = marks.last { $0.start <= now }?.range
        if current != spokenRange { spokenRange = current }
    }

    static let slowRate = AVSpeechUtteranceDefaultSpeechRate * 0.75
    /// A natural voice slowed for listening along; slower than this starts to sound stretched.
    static let slowPlayback: Float = 0.8

    /// The best installed voice for the language: premium, then enhanced, then the default.
    static func deviceVoice(for language: LearningLanguage) -> AVSpeechSynthesisVoice? {
        let code = language.speechCode
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == code }
        return voices.max { $0.quality.rawValue < $1.quality.rawValue }
            ?? AVSpeechSynthesisVoice(language: code)
    }
}

extension Speaker: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString characterRange: NSRange, utterance: AVSpeechUtterance) {
        let spoken = ObjectIdentifier(utterance)
        Task { @MainActor in
            guard let reading = self.deviceReading, reading.utterance == spoken else { return }
            self.spokenRange = NSRange(location: characterRange.location + reading.offset, length: characterRange.length)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let spoken = ObjectIdentifier(utterance)
        Task { @MainActor in
            // A new utterance may already have started; only the last one ends playback.
            if self.deviceReading?.utterance == spoken { self.finish(readThrough: true) }
        }
    }
}

extension Speaker: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            if self.player === player { self.finish(readThrough: true) }
        }
    }
}

/// Where natural voices come from: Echoknot's server, cached on this device.
struct NaturalVoiceSource {
    /// The longest text the server reads, after spaces are collapsed.
    static let maximumLength = 2000

    /// Natural voices read everything: Premium, with AI allowed.
    let isOpen: @MainActor () -> Bool
    /// Text may leave the device: AI allowed. The paywall's preview needs only this.
    let isAllowed: @MainActor () -> Bool
    let fetch: @Sendable (_ text: String, _ voice: String) async throws -> SpokenAudio

    /// The reading from this device's cache, or from the server (then cached).
    func reading(of text: String, voice: NaturalVoice) async throws -> SpokenAudio {
        let cache = SpeechCache.shared
        let key = SpeechCache.key(text: text, voice: voice.id)
        if let cached = cache.load(key) { return cached }
        let spoken = try await fetch(text, voice.id)
        cache.save(spoken, key: key)
        return spoken
    }
}

/// Natural readings kept on this device: replaying a story or word costs nothing and works offline.
/// In Caches, so the system may clear it; the newest few hundred are kept.
final class SpeechCache: Sendable {
    static let shared = SpeechCache()

    private let directory: URL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("NaturalVoices", isDirectory: true)
    private static let keep = 300

    static func key(text: String, voice: String) -> String {
        SHA256.hash(data: Data("\(voice)\n\(text)".utf8)).map { String(format: "%02x", $0) }.joined()
    }

    func load(_ key: String) -> SpokenAudio? {
        guard let audio = try? Data(contentsOf: directory.appendingPathComponent("\(key).mp3")),
              let marksData = try? Data(contentsOf: directory.appendingPathComponent("\(key).json")),
              let marks = try? JSONDecoder().decode([SpokenAudio.Mark].self, from: marksData) else { return nil }
        return SpokenAudio(audio: audio, marks: marks)
    }

    func save(_ spoken: SpokenAudio, key: String) {
        let manager = FileManager.default
        try? manager.createDirectory(at: directory, withIntermediateDirectories: true)
        guard let marks = try? JSONEncoder().encode(spoken.marks) else { return }
        try? marks.write(to: directory.appendingPathComponent("\(key).json"), options: .atomic)
        try? spoken.audio.write(to: directory.appendingPathComponent("\(key).mp3"), options: .atomic)
        prune()
    }

    private func prune() {
        let manager = FileManager.default
        guard let files = try? manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey]),
              files.count > Self.keep * 2 else { return }
        let dated = files.map { ($0, (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast) }
        for (file, _) in dated.sorted(by: { $0.1 < $1.1 }).prefix(files.count - Self.keep * 2) {
            try? manager.removeItem(at: file)
        }
    }
}

/// A text as the server reads it (spaces collapsed, trimmed), and the way back from its word
/// ranges to the text on screen.
struct Reading {
    let sent: String
    /// For each UTF-16 unit of `sent`, its offset in the original text.
    private let origin: [Int]

    init(_ text: String) {
        var units: [UInt16] = []
        var origin: [Int] = []
        var offset = 0
        var pendingSpace: Int?
        for scalar in text.unicodeScalars {
            let width = scalar.utf16.count
            if CharacterSet.whitespacesAndNewlines.contains(scalar) {
                if !units.isEmpty, pendingSpace == nil { pendingSpace = offset }
            } else {
                if let space = pendingSpace {
                    units.append(0x20)
                    origin.append(space)
                    pendingSpace = nil
                }
                for (index, unit) in scalar.utf16.enumerated() {
                    units.append(unit)
                    origin.append(offset + index)
                }
            }
            offset += width
        }
        sent = String(utf16CodeUnits: units, count: units.count)
        self.origin = origin
    }

    /// A word's range in the original text, trimmed to its letters (no quotes or punctuation).
    func range(in original: String) -> (SpokenAudio.Mark) -> SpokenAudio.Mark? {
        { mark in
            let start = mark.range.location, end = mark.range.location + mark.range.length
            guard mark.range.length > 0, start >= 0, end <= origin.count else { return nil }
            let mapped = NSRange(location: origin[start], length: origin[end - 1] + 1 - origin[start])
            guard let range = Range(mapped, in: original) else { return nil }
            let word = original[range]
            guard let first = word.firstIndex(where: { $0.isLetter || $0.isNumber }),
                  let last = word.lastIndex(where: { $0.isLetter || $0.isNumber }) else { return nil }
            return SpokenAudio.Mark(start: mark.start, range: NSRange(first...last, in: original))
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
