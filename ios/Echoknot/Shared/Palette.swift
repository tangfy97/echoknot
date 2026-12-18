import SwiftUI
import UIKit

// The palette, type and mark shared by the app and its widgets. The rest of the TangSpark
// styling (docs/DESIGN.md) is in Features/Shared/Theme.swift.

/// A quiet palette: paper, ink and one warm clay. Everything else is the system's.
/// Every text pair passes 4.5:1 in light, dark and both increased-contrast modes.
extension Color {
    /// In dark mode a sheet sits a step lighter than the page behind it, as the system's own
    /// backgrounds do, and a card a step lighter again.
    static let paper = Color(light: 0xF7F3EC, dark: 0x17130F, darkElevated: 0x1E1914)
    static let card = Color(light: 0xFFFDF9, dark: 0x2A231D, darkElevated: 0x302822)
    static let ink = Color(light: 0x231C17, dark: 0xF1EAE1, highContrastLight: 0x120D0A, highContrastDark: 0xFFFFFF)
    static let muted = Color(light: 0x6B5B4E, dark: 0xB3A597, highContrastLight: 0x4A3D33, highContrastDark: 0xDCD2C6)
    /// The outline of a text field: 3:1 against card and paper, as an input's edge needs.
    static let fieldBorder = Color(light: 0x968575, dark: 0x85746A, highContrastLight: 0x6B5B4E, highContrastDark: 0xB3A597)
    static let hairline = Color(light: 0xE1D8CC, dark: 0x3C3229, highContrastLight: 0xB5A797, highContrastDark: 0x7E6F61)
    static let clay = Color(light: 0x805E52, dark: 0xD1B09C, highContrastLight: 0x5E4238, highContrastDark: 0xE6CBBA)
    static let onAccent = Color(light: 0xFFFFFF, dark: 0x17130F, highContrastLight: 0xFFFFFF, highContrastDark: 0x0C0907)
    static let destructive = Color(light: 0xA8382E, dark: 0xF2857A, highContrastLight: 0x86271F, highContrastDark: 0xFFA79E)
    /// A knot's word inside an example or story.
    static let highlight = Color(light: 0xEDD6BD, dark: 0x66493B)
    static let highlightInk = Color(light: 0x4C3329, dark: 0xF7E6D1)

    init(light: UInt32, dark: UInt32, darkElevated: UInt32? = nil, highContrastLight: UInt32? = nil, highContrastDark: UInt32? = nil) {
        self.init(uiColor: UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            let darkValue = traits.userInterfaceLevel == .elevated ? darkElevated ?? dark : dark
            let value = traits.accessibilityContrast == .high
                ? (isDark ? highContrastDark ?? darkValue : highContrastLight ?? light)
                : (isDark ? darkValue : light)
            return UIColor(
                red: CGFloat((value >> 16) & 0xFF) / 255,
                green: CGFloat((value >> 8) & 0xFF) / 255,
                blue: CGFloat(value & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

extension Font {
    /// A knot's word on its own page.
    static let knotTitle = Font.system(.largeTitle, design: .serif).weight(.semibold)
    /// A knot's word in lists and cards.
    static let knotWord = Font.system(.title3, design: .serif).weight(.semibold)
    /// Story and example text.
    static let story = Font.system(.body, design: .serif)
    /// A story on its own page, set a step larger for reading.
    static let reading = Font.system(.title3, design: .serif)
}

/// Echoknot's mark, from the app icon: two rings linked like a knot, the word in ink and its echo
/// in clay, over at one crossing and under at the other. Decoration only; it sits where a page
/// begins or ends and in empty states, never as a control.
struct KnotMark: View {
    /// What the mark sits on, so the gaps at the crossings read as space.
    var background: Color = .paper
    @ScaledMetric(relativeTo: .body) private var defaultHeight: CGFloat = 20
    var height: CGFloat?

    var body: some View {
        let size = height ?? defaultHeight
        Canvas { context, canvas in
            let line = max(1.25, canvas.height * 0.09)
            let radius = (canvas.height - line) / 2
            let offset = radius * 0.95
            let center = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
            let word = CGPoint(x: center.x - offset / 2, y: center.y)
            let echo = CGPoint(x: center.x + offset / 2, y: center.y)
            // Where the rings cross, as an angle on the word's ring.
            let crossing = acos((offset / 2) / radius)

            func arc(_ ring: CGPoint, from start: Double, to end: Double) -> Path {
                Path { $0.addArc(center: ring, radius: radius, startAngle: .radians(start), endAngle: .radians(end), clockwise: false) }
            }
            func ring(_ point: CGPoint) -> Path { arc(point, from: 0, to: 2 * .pi) }
            let stroke = StrokeStyle(lineWidth: line, lineCap: .round)
            let gap = StrokeStyle(lineWidth: line * 2.6, lineCap: .butt)
            let span = 0.32

            context.stroke(ring(echo), with: .color(.clay), style: stroke)
            context.stroke(ring(word), with: .color(.ink), style: stroke)
            // Top crossing: the word passes over its echo.
            let top = arc(word, from: -crossing - span, to: -crossing + span)
            context.stroke(top, with: .color(background), style: gap)
            context.stroke(top, with: .color(.ink), style: StrokeStyle(lineWidth: line, lineCap: .butt))
            // Bottom crossing: the echo passes over the word.
            let bottomAngle = Double.pi - crossing
            let bottom = arc(echo, from: bottomAngle - span, to: bottomAngle + span)
            context.stroke(bottom, with: .color(background), style: gap)
            context.stroke(bottom, with: .color(.clay), style: StrokeStyle(lineWidth: line, lineCap: .butt))
        }
        .frame(width: size * 1.5, height: size)
        .accessibilityHidden(true)
    }
}

/// A hairline with the knot mark at its middle: a section break, as in a book.
struct KnotRule: View {
    var background: Color = .paper

    var body: some View {
        HStack(spacing: 12) {
            Rectangle().fill(Color.hairline).frame(height: 1)
            KnotMark(background: background)
            Rectangle().fill(Color.hairline).frame(height: 1)
        }
        .accessibilityHidden(true)
    }
}
