import SwiftUI
import UIKit

// The TangSpark design language (see docs/DESIGN.md): paper, ink and one accent, native glass for
// controls, content on cards. All custom styling lives in this file.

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

    /// Part-of-speech hue, used only next to the part-of-speech label.
    static func partOfSpeech(_ partOfSpeech: WordPartOfSpeech?) -> Color {
        switch partOfSpeech {
        case .noun: Color(light: 0x4D6699, dark: 0x9EB3DB)
        case .verb: Color(light: 0x945C33, dark: 0xD6A875)
        case .adjective: Color(light: 0x3D7557, dark: 0x8FBA9E)
        case .adverb: Color(light: 0x705799, dark: 0xB8A3DB)
        default: .muted
        }
    }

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

/// One inset for every screen's content, toolbars aside.
enum Metrics {
    static let margin: CGFloat = 20
    static let groupRadius: CGFloat = 24
    /// The widest a column of text and rows gets on iPad.
    static let readableWidth: CGFloat = 680
}

// MARK: - Glass controls

/// Related glass controls blend as one group on iOS 26.
struct GlassControls<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: 16) { content }
        } else {
            content
        }
    }
}

/// A screen's main action, pinned above the tab bar with the system scroll edge.
struct ActionBar<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        GlassControls {
            content
                .frame(maxWidth: .infinity)
                .primaryAction()
                .controlSize(.large)
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.vertical, 12)
        .modifier(LegacyBarBackground())
    }
}

private struct LegacyBarBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) { content } else { content.background(.bar) }
    }
}

private struct NativeActionStyle: ViewModifier {
    var prominent: Bool

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            if prominent {
                content.buttonStyle(.glassProminent).tint(.clay).foregroundStyle(Color.onAccent)
            } else {
                content.buttonStyle(.glass).tint(.clay)
            }
        } else {
            if prominent {
                content.buttonStyle(.borderedProminent).tint(.clay).foregroundStyle(Color.onAccent)
            } else {
                content.buttonStyle(.bordered).tint(.clay)
            }
        }
    }
}

private struct FloatingBar<Bar: View>: ViewModifier {
    var bar: Bar

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.safeAreaBar(edge: .bottom, spacing: 0) { bar }
        } else {
            content.safeAreaInset(edge: .bottom, spacing: 0) { bar }
        }
    }
}

extension View {
    /// The one main action on a screen.
    func primaryAction() -> some View { modifier(NativeActionStyle(prominent: true)) }
    /// Actions beside the main one.
    func secondaryAction() -> some View { modifier(NativeActionStyle(prominent: false)) }
    /// One control that turns prominent while it is the active one, such as the voice playing.
    func nativeAction(prominent: Bool) -> some View { modifier(NativeActionStyle(prominent: prominent)) }
    /// Pins a bar to the bottom edge with the system scroll edge effect.
    func floatingBar<Bar: View>(@ViewBuilder content: () -> Bar) -> some View {
        modifier(FloatingBar(bar: content()))
    }

    /// Widens a small control's tap area to 44 points without moving anything around it.
    func tapTarget(_ glyph: CGFloat = 24) -> some View {
        contentShape(Rectangle().inset(by: -max(0, (44 - glyph) / 2)))
    }

    /// A small lock on a Premium control the learner doesn't have yet. VoiceOver reads it as the
    /// control's value, and it grows with the text size.
    func premiumLock(_ locked: Bool) -> some View {
        modifier(PremiumLock(locked: locked))
    }

    /// A text field on a card: its outline meets 3:1 and turns clay while it has focus.
    func inputField(focused: Bool) -> some View {
        padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(Color.paper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(focused ? Color.clay : Color.fieldBorder, lineWidth: focused ? 1.5 : 1)
            )
    }

    /// A card for content: knots, examples, stories.
    func contentGroup() -> some View {
        background(Color.card, in: RoundedRectangle(cornerRadius: Metrics.groupRadius, style: .continuous))
    }

    /// Paper behind a List or Form; rows set `.listRowBackground(Color.card)`.
    /// On wide screens the content keeps a readable column.
    func paperBackground() -> some View {
        scrollContentBackground(.hidden)
            .frame(maxWidth: Metrics.readableWidth)
            .frame(maxWidth: .infinity)
            .background(Color.paper.ignoresSafeArea())
    }
}

// MARK: - Group titles

/// The title above a group of content: Today's groups and every List section.
struct GroupTitle: View {
    private let text: Text

    init(_ key: LocalizedStringKey) { text = Text(key) }
    init(_ text: Text) { self.text = text }
    init(verbatim string: String) { text = Text(verbatim: string) }

    var body: some View {
        text
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.muted)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
    }
}

extension Section where Parent == GroupTitle, Footer == EmptyView, Content: View {
    init(titled title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { GroupTitle(title) })
    }

    init(titled title: GroupTitle, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { title })
    }
}

/// A label above its value, inside a content group: forms of a word, notes, phrases.
struct FieldBlock<Content: View>: View {
    let title: Text
    @ViewBuilder var content: Content

    init(_ key: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        title = Text(key)
        self.content = content()
    }

    init(verbatim string: String, @ViewBuilder content: () -> Content) {
        title = Text(verbatim: string)
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            title
                .font(.subheadline)
                .foregroundStyle(Color.muted)
            content
                .foregroundStyle(Color.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// A form field with its name above it, so the name stays once the field is filled. The field
/// carries the same name for VoiceOver, so the visible one is hidden from it.
struct LabeledField<Field: View>: View {
    let title: Text
    @ViewBuilder var field: Field

    init(_ key: LocalizedStringKey, @ViewBuilder field: () -> Field) {
        title = Text(key)
        self.field = field()
    }

    init(verbatim string: String, @ViewBuilder field: () -> Field) {
        title = Text(verbatim: string)
        self.field = field()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            title
                .font(.footnote)
                .foregroundStyle(Color.muted)
                .accessibilityHidden(true)
            field
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Labels and motion

/// A label whose symbol sits in a fixed, centred column, so stacked rows share one title edge.
struct IconColumnLabelStyle: LabelStyle {
    var iconColor: Color = .clay
    @ScaledMetric(relativeTo: .body) private var column: CGFloat = 28

    func makeBody(configuration: Configuration) -> some View {
        Row(configuration: configuration, iconColor: iconColor, column: column)
    }

    /// At accessibility sizes the symbol goes, so the title keeps whole words.
    private struct Row: View {
        let configuration: Configuration
        let iconColor: Color
        let column: CGFloat
        @Environment(\.dynamicTypeSize) private var dynamicTypeSize

        var body: some View {
            if dynamicTypeSize.isAccessibilitySize {
                configuration.title
            } else {
                HStack(spacing: 12) {
                    configuration.icon
                        .foregroundStyle(iconColor)
                        .frame(width: column, alignment: .center)
                    configuration.title
                }
            }
        }
    }
}

extension LabelStyle where Self == IconColumnLabelStyle {
    static var iconColumn: IconColumnLabelStyle { IconColumnLabelStyle() }
}

enum FlowMotion {
    /// Inserting and removing content: a short ease, or a fade under Reduce Motion.
    static var change: Animation {
        UIAccessibility.isReduceMotionEnabled ? .linear(duration: 0.12) : .smooth(duration: 0.3)
    }

    /// Something the learner acted on moving to where it now lives: a saved word into today's words.
    static var travel: Animation {
        UIAccessibility.isReduceMotionEnabled ? .linear(duration: 0.12) : .smooth(duration: 0.4)
    }

    /// Changes that follow every keystroke: a quick fade, never a move.
    static let keystroke: Animation = .easeOut(duration: 0.15)
}

extension AnyTransition {
    /// New content settling into place: up a few points as it fades in. A fade under Reduce Motion.
    static var settle: AnyTransition {
        UIAccessibility.isReduceMotionEnabled
            ? .opacity
            : .asymmetric(insertion: .opacity.combined(with: .offset(y: 8)), removal: .opacity)
    }
}

/// The clay lock that marks a Premium feature. It grows with the text size.
struct PremiumLockBadge: View {
    @ScaledMetric(relativeTo: .caption2) var size: CGFloat = 16

    var body: some View {
        Image(systemName: "lock.fill")
            .font(.system(size: size * 0.56, weight: .bold))
            .foregroundStyle(Color.onAccent)
            .frame(width: size, height: size)
            .background(Color.clay, in: .circle)
            .accessibilityHidden(true)
    }
}

/// The badge on a control's corner. Rows with text to the edge put the badge in line instead.
private struct PremiumLock: ViewModifier {
    let locked: Bool
    @ScaledMetric(relativeTo: .caption2) private var badge: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .topTrailing) {
                if locked {
                    PremiumLockBadge(size: badge)
                        .offset(x: badge * 0.375, y: -badge * 0.375)
                }
            }
            .accessibilityValue(locked ? Text("Premium") : Text(verbatim: ""))
    }
}

/// A disclosure whose chevron takes the label's color, so a muted label isn't led by an ink arrow.
/// The chevron turns down as the content opens.
struct QuietDisclosureStyle: DisclosureGroupStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(FlowMotion.change) { configuration.isExpanded.toggle() }
            } label: {
                HStack(spacing: 8) {
                    configuration.label
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .rotationEffect(.degrees(configuration.isExpanded ? 90 : 0))
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityValue(configuration.isExpanded ? Text("Expanded") : Text("Collapsed"))
            if configuration.isExpanded {
                configuration.content
                    .transition(.settle)
            }
        }
    }
}

// MARK: - The knot mark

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

// MARK: - Marked words

/// What a marked run of text is: a knot's word, or the word being read aloud.
enum WordMark: TextAttribute {
    case knot
    case spoken
}

/// The knot a marked word opens when tapped.
struct WordLink: TextAttribute {
    let knotID: String
}

/// Where the renderer drew each linked word, so a tap on the text can find the word under it.
final class WordFrames: @unchecked Sendable {
    private var frames: [(rect: CGRect, knotID: String)] = []

    func reset() { frames.removeAll() }

    func record(_ rect: CGRect, knotID: String) { frames.append((rect, knotID)) }

    /// The word at `point`, with a little slack around each so a fingertip finds it.
    func knotID(at point: CGPoint) -> String? {
        frames.first { $0.rect.insetBy(dx: -4, dy: -6).contains(point) }?.knotID
    }
}

/// Draws a soft, rounded mark behind each marked run, like a highlighter, instead of the square
/// background an attributed string gets (iOS 18 and later).
@available(iOS 18.0, *)
struct WordMarkRenderer: TextRenderer {
    var frames: WordFrames?

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        frames?.reset()
        for line in layout {
            for run in line {
                if let mark = run[WordMark.self] {
                    let rect = run.typographicBounds.rect.insetBy(dx: -2.5, dy: 0.5)
                    let shape = RoundedRectangle(cornerRadius: min(6, rect.height / 4), style: .continuous).path(in: rect)
                    context.fill(shape, with: .color(mark == .spoken ? Color.clay : Color.highlight))
                }
                if let link = run[WordLink.self] {
                    frames?.record(run.typographicBounds.rect, knotID: link.knotID)
                }
                context.draw(run)
            }
        }
    }
}

extension View {
    /// An empty state in the app's own ink and muted, not the system's gray.
    func emptyStateStyle() -> some View {
        foregroundStyle(Color.ink, Color.muted)
    }

    /// Rounds the marks `Highlight.text` sets (iOS 18 and later; square before).
    @ViewBuilder
    func markedWords() -> some View {
        if #available(iOS 18.0, *) {
            textRenderer(WordMarkRenderer())
        } else {
            self
        }
    }

    /// Rounds the marks and opens a linked word's knot when it's tapped. Before iOS 18 the words
    /// are plain links, which the `openURL` action handles.
    @ViewBuilder
    func markedWords(frames: WordFrames, open: @escaping (String) -> Void) -> some View {
        if #available(iOS 18.0, *) {
            textRenderer(WordMarkRenderer(frames: frames))
                .onTapGesture(coordinateSpace: .local) { point in
                    if let id = frames.knotID(at: point) { open(id) }
                }
        } else {
            self
        }
    }
}
