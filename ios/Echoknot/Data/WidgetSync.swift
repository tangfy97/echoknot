import Foundation
import WidgetKit

extension WidgetSnapshot {
    /// The words with a meaning, oldest first, and the learning language's sayings, in the
    /// learner's language: what Today's knot of the day and saying are chosen from.
    init(knots: [Knot], language: LearningLanguage, locale: LearnerLocale = .current) {
        words = knots.filter { !$0.isDeleted && !$0.needsMeaning }
            .sorted { $0.createdAt < $1.createdAt }
            .map { Word(id: $0.id, word: $0.displayWord, meaning: $0.translation, createdAt: $0.createdAt) }
        sayings = Saying.all(for: language).map { Line(text: $0.text, meaning: $0.meaning(for: locale)) }
    }
}

extension LibraryStore {
    /// Hands the widgets the latest words; they redraw only when something changed.
    func updateWidgets() {
        let snapshot = WidgetSnapshot(knots: knots, language: preferences.learningLanguage)
        if (try? snapshot.save()) == true {
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.widgetKind)
        }
    }
}
