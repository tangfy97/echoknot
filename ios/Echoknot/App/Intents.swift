import AppIntents
import Foundation

extension Notification.Name {
    /// A word waits in the share inbox, from Siri or Shortcuts while the app is open.
    static let sharedWordsWaiting = Notification.Name("sharedWordsWaiting")
}

/// "Add a word to Echoknot": the word waits in the inbox, as a shared one does, and joins the
/// library, filled by AI, as soon as the app is open.
struct AddKnotIntent: AppIntent {
    static let title: LocalizedStringResource = "Add a word"
    static let description = IntentDescription("Saves a word to Echoknot.")

    @Parameter(title: "Word", requestValueDialog: "Which word?")
    var word: String

    static var parameterSummary: some ParameterSummary {
        Summary("Add \(\.$word)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw $word.needsValueError("Which word?") }
        try ShareInbox.append(SharedCapture(word: trimmed))
        NotificationCenter.default.post(name: .sharedWordsWaiting, object: nil)
        return .result(dialog: "Saved “\(trimmed)”.")
    }
}

/// "Echoknot knot of the day": the word Today and the widgets show, with its meaning.
struct KnotOfTheDayIntent: AppIntent {
    static let title: LocalizedStringResource = "Knot of the day"
    static let description = IntentDescription("Today's word and its meaning.")

    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        guard let word = WidgetSnapshot.load()?.word(on: .now) else {
            return .result(value: "", dialog: "No words yet.")
        }
        return .result(value: word.word, dialog: "\(word.word): \(word.meaning)")
    }
}

struct EchoknotShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddKnotIntent(),
            phrases: ["Add a word to \(.applicationName)", "Save a word in \(.applicationName)"],
            shortTitle: "Add a word",
            systemImageName: "plus"
        )
        AppShortcut(
            intent: KnotOfTheDayIntent(),
            phrases: ["\(.applicationName) knot of the day", "What's my \(.applicationName) word today"],
            shortTitle: "Knot of the day",
            systemImageName: "sun.max"
        )
    }
}
