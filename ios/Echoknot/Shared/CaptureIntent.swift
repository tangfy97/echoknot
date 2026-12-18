import AppIntents
import Foundation

extension Notification.Name {
    /// The capture control was pressed: Today's field takes the cursor.
    static let captureRequested = Notification.Name("captureRequested")
}

/// Opens Echoknot with the cursor in Today's field. Runs in the app, from the Control Center,
/// Lock Screen or Action button control.
struct CaptureIntent: AppIntent {
    static let title: LocalizedStringResource = "Capture a word"
    static let description = IntentDescription("Opens Echoknot, ready for a word.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        CaptureIntent.isPending = true
        NotificationCenter.default.post(name: .captureRequested, object: nil)
        return .result()
    }

    /// Set until the app has put the cursor in the field, for a launch that starts here.
    @MainActor static var isPending = false
}
