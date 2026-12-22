import Foundation
import Observation
import UIKit

/// Reads the wordbook aloud, one word after another: the word, a moment to recall it, its meaning.
/// The word's voice is the learner's choice; the meaning is read by the device.
@MainActor
@Observable
final class WordbookPlayer {
    /// The knot being read. Hands-free, so the screen stays on meanwhile.
    private(set) var currentID: String? {
        didSet { UIApplication.shared.isIdleTimerDisabled = currentID != nil }
    }
    @ObservationIgnored private var run: Task<Void, Never>?
    /// Where it was stopped, so Listen goes on from there.
    @ObservationIgnored private var resumeID: String?

    var isPlaying: Bool { currentID != nil }

    func start(_ knots: [Knot]) {
        stop()
        let knots = knots.filter { !$0.needsMeaning }
        guard !knots.isEmpty else { return }
        let first = resumeID.flatMap { id in knots.firstIndex { $0.id == id } } ?? 0
        currentID = knots[first].id
        run = Task {
            for knot in knots[first...] {
                currentID = knot.id
                resumeID = knot.id
                guard await say(knot) else { return finish() }
            }
            resumeID = nil
            finish()
        }
    }

    func stop() {
        guard let run else { return }
        run.cancel()
        self.run = nil
        currentID = nil
        if Speaker.shared.speakingID?.hasPrefix(Self.prefix) == true { Speaker.shared.stop() }
    }

    private func finish() {
        guard !Task.isCancelled else { return }
        run = nil
        currentID = nil
    }

    /// False once it was stopped, or something else is being read.
    private func say(_ knot: Knot) async -> Bool {
        let id = Self.prefix + knot.id
        guard await Speaker.shared.read(knot.displayWord, language: knot.language, id: id), await pause(1.2),
              await Speaker.shared.read(knot.translation, language: LearnerLocale.current.spokenLanguage, id: id, trying: .device)
        else { return false }
        return await pause(0.9)
    }

    /// A silence nothing else may fill.
    private func pause(_ seconds: Double) async -> Bool {
        try? await Task.sleep(for: .seconds(seconds))
        return !Task.isCancelled && Speaker.shared.speakingID == nil
    }

    private static let prefix = "wordbook:"
}

private extension LearnerLocale {
    /// The voice that reads meanings.
    var spokenLanguage: LearningLanguage { self == .english ? .english : .chinese }
}
