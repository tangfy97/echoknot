import Foundation
import WidgetKit

extension WidgetSnapshot {
    /// The words with a meaning, oldest first, and the learning language's sayings, in the
    /// learner's language: what Today's knot of the day and saying are chosen from.
    init(knots: [Knot], language: LearningLanguage, locale: LearnerLocale = .current) {
        words = knots.filter { !$0.isDeleted && !$0.needsMeaning }
            .sorted { $0.createdAt < $1.createdAt }
            .map {
                Word(
                    id: $0.id, word: $0.displayWord, meaning: $0.translation, createdAt: $0.createdAt.truncatedToMillis,
                    term: $0.word, example: $0.example?.nilIfEmpty, exampleMeaning: $0.exampleTranslation?.nilIfEmpty
                )
            }
        sayings = Saying.all(for: language).map { Line(text: $0.text, meaning: $0.meaning(for: locale)) }
    }
}

extension LibraryStore {
    /// Hands the widgets and iPhone search the latest words; both update only when something
    /// changed.
    func updateWidgets() {
        let snapshot = WidgetSnapshot(knots: knots, language: preferences.learningLanguage)
        let changed = (try? snapshot.save()) == true
        if changed {
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.widgetKind)
        }
        if changed || SpotlightIndex.needsFirstBuild {
            SpotlightIndex.replace(with: snapshot.words)
        }
    }
}

extension LibraryStore {
    /// Adds the words saved from other apps' share sheets, in the learning language, and returns
    /// the new knots. A word already in the library isn't added twice; it only gains the sentence.
    func importSharedWords(_ captures: [SharedCapture] = ShareInbox.take()) -> [Knot] {
        let language = preferences.learningLanguage
        var added: [Knot] = []
        for capture in captures {
            let word = capture.word.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !word.isEmpty else { continue }
            if var existing = knots.first(where: { !$0.isDeleted && $0.language == language && $0.word.compare(word, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }) {
                // Already saved: keep the sentence as where it was met, if there was none.
                if existing.context?.nilIfEmpty == nil, let context = capture.context?.nilIfEmpty {
                    existing.context = context
                    updateKnot(existing)
                }
                continue
            }
            added.append(addKnot(Knot(word: word, language: language, context: capture.context?.nilIfEmpty)))
        }
        return added
    }
}
