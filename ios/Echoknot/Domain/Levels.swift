import SwiftUI

enum ProficiencyLevel: String, Codable, CaseIterable, Sendable {
    case beginnerA2
    case intermediateB1B2
    case advancedC1

    var cefrLabel: String {
        switch self {
        case .beginnerA2:
            return "A2"
        case .intermediateB1B2:
            return "B1-B2"
        case .advancedC1:
            return "C1"
        }
    }
}

enum ThemeMode: String, Codable, CaseIterable, Sendable {
    case system
    case light
    case dark

    /// Returns nil for `.system` so SwiftUI follows the device preference automatically.
    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light:  return .light
        case .dark:   return .dark
        }
    }
}
