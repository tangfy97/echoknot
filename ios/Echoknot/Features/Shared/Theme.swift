import SwiftUI
import UIKit

/// Colour roles. The accent is the asset catalog's AccentColor (clay); every text pair here
/// passes 4.5:1 in both appearances.
enum Palette {
    /// Clay. The asset catalog's AccentColor, applied with `.tint` at the root.
    static let accent = Color("AccentColor")
    /// Warm linen page behind lists and forms.
    static let background = dynamic(light: (0.98, 0.96, 0.93), dark: (0.095, 0.085, 0.075))
    /// Rows and cards.
    static let surface = dynamic(light: (1.0, 0.988, 0.97), dark: (0.155, 0.137, 0.122))
    static let secondaryText = dynamic(light: (0.43, 0.36, 0.30), dark: (0.68, 0.62, 0.56))
    /// Label on an accent fill.
    static let onAccent = dynamic(light: (1, 1, 1), dark: (0.12, 0.09, 0.075))
    static let destructive = dynamic(light: (0.66, 0.22, 0.18), dark: (0.95, 0.52, 0.45))
    /// A knot's word inside an example or story.
    static let highlight = dynamic(light: (0.93, 0.84, 0.74), dark: (0.40, 0.29, 0.23))
    static let highlightText = dynamic(light: (0.30, 0.20, 0.16), dark: (0.97, 0.90, 0.82))

    /// Part-of-speech hue, used only next to the part-of-speech label.
    static func partOfSpeech(_ partOfSpeech: WordPartOfSpeech?) -> Color {
        switch partOfSpeech {
        case .noun: dynamic(light: (0.30, 0.40, 0.60), dark: (0.62, 0.70, 0.86))
        case .verb: dynamic(light: (0.58, 0.36, 0.20), dark: (0.84, 0.66, 0.46))
        case .adjective: dynamic(light: (0.24, 0.46, 0.34), dark: (0.56, 0.73, 0.62))
        case .adverb: dynamic(light: (0.44, 0.34, 0.60), dark: (0.72, 0.64, 0.86))
        default: dynamic(light: (0.45, 0.42, 0.38), dark: (0.70, 0.66, 0.62))
        }
    }

    private static func dynamic(light: (Double, Double, Double), dark: (Double, Double, Double)) -> Color {
        Color(UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
    }
}

extension Font {
    /// A knot's word on its own page.
    static let knotTitle = Font.system(.largeTitle, design: .serif).weight(.semibold)
    /// A knot's word in lists and cards.
    static let knotWord = Font.system(.title3, design: .serif).weight(.semibold)
    /// Story text.
    static let story = Font.system(.body, design: .serif)
}

enum Appearance {
    /// Serif large titles in navigation bars, to match knot words.
    static func configure() {
        let base = UIFont.preferredFont(forTextStyle: .largeTitle)
        if let serif = base.fontDescriptor.withDesign(.serif)?.withSymbolicTraits(.traitBold) {
            UINavigationBar.appearance().largeTitleTextAttributes = [.font: UIFont(descriptor: serif, size: 0)]
        }
    }
}

extension View {
    /// Warm page behind a List or Form, with surface-coloured rows.
    func libraryBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(Palette.background.ignoresSafeArea())
    }
}

/// The filled, full-width button for a screen's one main action.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Palette.onAccent)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Palette.accent.opacity(isEnabled ? 1 : 0.4), in: .rect(cornerRadius: 14))
            .scaleEffect(configuration.isPressed && isEnabled ? 0.96 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { .init() }
}

/// Pins a screen's main action above the tab bar.
struct BottomAction<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 8)
            .background(Palette.background.opacity(0.94).ignoresSafeArea(edges: .bottom))
    }
}
