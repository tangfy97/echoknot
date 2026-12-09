#!/usr/bin/env swift
// Renders the Echoknot app icon. Now: the knot mark (two linked rings, the word in ink and its echo
// in clay), the same sign the app draws in code (`KnotMark`).
// Earlier, in the TangSpark style (MaskCopy, ReceiptPack): one everyday object outlined in ink, text
// as gray bars, and one clay detail laid over the outline. Echo + knot:
//   links: two speech bubbles, a word and its echo, linked like rings (over and under).
//   loop:  one speech bubble whose tail is a rope tied in a loop.
//   tied:  a word card with a ribbon tied around it in a bow, to remember it.
// Earlier: book (a wordbook with a bookmark), card (a word card with a speech bubble).
// Usage: swift scripts/icon.swift [variant] [out-dir]   (default: knot, into the app icon set)
import AppKit
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum Appearance: String, CaseIterable { case light, dark, tinted }

struct Palette {
    let paper: CGColor
    let ink: CGColor
    let bar: CGColor
    let clay: CGColor
    let transparentBackground: Bool
    /// The top of the knot icon's background, when it falls off toward `paper`.
    var paperTop: CGColor? = nil

    static func of(_ appearance: Appearance) -> Palette {
        switch appearance {
        case .light:
            Palette(paper: rgb(0xF2EBE1), ink: rgb(0x231C17), bar: rgb(0x231C17, 0.3), clay: rgb(0x9A6B58), transparentBackground: false, paperTop: rgb(0xFBF8F3))
        case .dark:
            Palette(paper: rgb(0x18130F), ink: rgb(0xF1EAE1), bar: rgb(0xF1EAE1, 0.32), clay: rgb(0xD1A68C), transparentBackground: false, paperTop: rgb(0x2A221C))
        case .tinted:
            Palette(paper: rgb(0x000000), ink: rgb(0xFFFFFF), bar: rgb(0xFFFFFF, 0.4), clay: rgb(0xBDBDBD), transparentBackground: false)
        }
    }
}

func rgb(_ v: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: a)
}

final class Canvas {
    let ctx: CGContext
    let palette: Palette
    let line: CGFloat = 32

    init(palette: Palette) {
        self.palette = palette
        ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(palette.paper)
        ctx.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
        // Draw with the origin top-left.
        ctx.translateBy(x: 0, y: 1024)
        ctx.scaleBy(x: 1, y: -1)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
    }

    func outline(_ rect: CGRect, radius: CGFloat, color: CGColor) {
        ctx.setStrokeColor(color)
        ctx.setLineWidth(line)
        ctx.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
        ctx.strokePath()
    }

    func bar(_ rect: CGRect, _ color: CGColor) {
        ctx.setFillColor(color)
        let radius = min(rect.height / 2, 12)
        ctx.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
        ctx.fillPath()
    }

    /// Fills `path`, first cutting a paper-coloured margin around it through whatever is below,
    /// the way ReceiptPack's clip cuts the receipt's edge.
    func overlay(_ shapes: [CGPath], fill: CGColor, gap: CGFloat = 22) {
        ctx.setStrokeColor(palette.paper)
        ctx.setLineWidth(gap * 2)
        for shape in shapes { ctx.addPath(shape); ctx.strokePath() }
        ctx.setFillColor(fill)
        for shape in shapes { ctx.addPath(shape); ctx.fillPath() }
    }

    func text(_ string: String, size: CGFloat, color: CGColor, origin: CGPoint) {
        let font = NSFont.systemFont(ofSize: size, weight: .bold)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: [
            .font: font, .foregroundColor: NSColor(cgColor: color)!, .kern: -size * 0.02,
        ]))
        let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        ctx.saveGState()
        // `origin` is the glyphs' top-left; text draws with y up, so flip locally.
        ctx.translateBy(x: origin.x - bounds.minX, y: origin.y + bounds.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.textPosition = .zero
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }
}

func drawBook(_ c: Canvas) {
    let p = c.palette
    // The book, upright, with its spine on the left.
    let book = CGRect(x: 276, y: 184, width: 472, height: 680)
    c.outline(book, radius: 56, color: p.ink)
    c.ctx.setStrokeColor(p.ink)
    c.ctx.setLineWidth(c.line)
    c.ctx.move(to: CGPoint(x: 362, y: book.minY + 4))
    c.ctx.addLine(to: CGPoint(x: 362, y: book.maxY - 4))
    c.ctx.strokePath()

    // A word, its meaning, and an example with the word marked.
    c.text("Aa", size: 136, color: p.ink, origin: CGPoint(x: 424, y: 300))
    c.bar(CGRect(x: 424, y: 486, width: 240, height: 30), p.bar)
    c.bar(CGRect(x: 424, y: 546, width: 172, height: 30), p.bar)
    c.bar(CGRect(x: 424, y: 644, width: 78, height: 30), p.bar)
    c.bar(CGRect(x: 522, y: 636, width: 142, height: 46), p.clay)
    c.bar(CGRect(x: 424, y: 712, width: 206, height: 30), p.bar)
    c.bar(CGRect(x: 424, y: 772, width: 130, height: 30), p.bar)

    // The bookmark ribbon over the top edge, near the book's corner, notched at its end.
    let ribbon = CGMutablePath()
    let left: CGFloat = 628, right: CGFloat = 708, top: CGFloat = 118, bottom: CGFloat = 392
    ribbon.move(to: CGPoint(x: left + 14, y: top))
    ribbon.addLine(to: CGPoint(x: right - 14, y: top))
    ribbon.addQuadCurve(to: CGPoint(x: right, y: top + 14), control: CGPoint(x: right, y: top))
    ribbon.addLine(to: CGPoint(x: right, y: bottom))
    ribbon.addLine(to: CGPoint(x: (left + right) / 2, y: bottom - 44))
    ribbon.addLine(to: CGPoint(x: left, y: bottom))
    ribbon.addLine(to: CGPoint(x: left, y: top + 14))
    ribbon.addQuadCurve(to: CGPoint(x: left + 14, y: top), control: CGPoint(x: left, y: top))
    ribbon.closeSubpath()
    c.overlay([ribbon], fill: p.clay)
}

func drawCard(_ c: Canvas) {
    let p = c.palette
    let card = CGRect(x: 164, y: 268, width: 640, height: 440)
    c.outline(card, radius: 60, color: p.ink)
    c.text("Aa", size: 150, color: p.ink, origin: CGPoint(x: 246, y: 350))
    c.bar(CGRect(x: 246, y: 540, width: 250, height: 30), p.bar)
    c.bar(CGRect(x: 246, y: 606, width: 90, height: 30), p.bar)
    c.bar(CGRect(x: 356, y: 598, width: 140, height: 46), p.clay)

    // A speech bubble on the corner: the stories Echoknot writes with your words.
    let rect = CGRect(x: 560, y: 520, width: 300, height: 220)
    let bubble = CGPath(roundedRect: rect, cornerWidth: 60, cornerHeight: 60, transform: nil)
    let tail = CGMutablePath()
    tail.move(to: CGPoint(x: rect.minX + 70, y: rect.maxY - 30))
    tail.addLine(to: CGPoint(x: rect.minX + 44, y: rect.maxY + 70))
    tail.addLine(to: CGPoint(x: rect.minX + 160, y: rect.maxY - 30))
    tail.closeSubpath()
    c.overlay([bubble, tail], fill: p.clay)
    c.ctx.setFillColor(p.paper)
    for i in 0..<3 {
        let x = rect.midX + CGFloat(i - 1) * 74
        c.ctx.fillEllipse(in: CGRect(x: x - 22, y: rect.midY - 22, width: 44, height: 44))
    }
}

extension Canvas {
    func stroke(_ path: CGPath, _ color: CGColor, width: CGFloat? = nil) {
        ctx.setStrokeColor(color)
        ctx.setLineWidth(width ?? line)
        ctx.addPath(path)
        ctx.strokePath()
    }

    /// Lifts `path` over whatever crosses it near `point`: a paper gap on both sides, then the
    /// stroke redrawn on top, only inside a small circle around the crossing.
    func cross(at point: CGPoint, over path: CGPath, color: CGColor, reach: CGFloat = 58) {
        func clip(_ radius: CGFloat) {
            ctx.addEllipse(in: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2))
            ctx.clip()
        }
        ctx.saveGState(); clip(reach); stroke(path, palette.paper, width: line + 40); ctx.restoreGState()
        ctx.saveGState(); clip(reach + 6); stroke(path, color); ctx.restoreGState()
    }

    /// A speech bubble: a rounded rectangle whose bottom edge runs out to a tail between x `a` and `b`.
    func bubble(_ rect: CGRect, radius r: CGFloat, tail: (a: CGFloat, b: CGFloat, tip: CGPoint)? = nil) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: rect.minX + r, y: rect.minY))
        p.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY), radius: r)
        p.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.maxY), radius: r)
        if let tail {
            p.addLine(to: CGPoint(x: tail.b, y: rect.maxY))
            p.addLine(to: tail.tip)
            p.addLine(to: CGPoint(x: tail.a, y: rect.maxY))
        }
        p.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.minY), radius: r)
        p.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.minY), radius: r)
        p.closeSubpath()
        return p
    }
}

/// Two speech bubbles linked like rings: the word (ink, "Aa") and its echo (clay, a line of story
/// with the word marked). The left one passes over at the top crossing, the right one at the bottom.
func drawLinks(_ c: Canvas) {
    let p = c.palette
    let left = CGRect(x: 140, y: 196, width: 450, height: 340)
    let right = CGRect(x: 434, y: 400, width: 450, height: 340)
    let word = c.bubble(left, radius: 92, tail: (a: 240, b: 306, tip: CGPoint(x: 212, y: 610)))
    let echo = c.bubble(right, radius: 92, tail: (a: 718, b: 784, tip: CGPoint(x: 812, y: 814)))
    c.stroke(word, p.ink)
    c.stroke(echo, p.clay)
    c.cross(at: CGPoint(x: left.maxX, y: right.minY), over: word, color: p.ink)
    c.cross(at: CGPoint(x: right.minX, y: left.maxY), over: echo, color: p.clay)

    c.text("Aa", size: 124, color: p.ink, origin: CGPoint(x: 214, y: 268))
    c.bar(CGRect(x: 494, y: 596, width: 84, height: 28), p.bar)
    c.bar(CGRect(x: 596, y: 588, width: 150, height: 44), p.clay)
    c.bar(CGRect(x: 494, y: 652, width: 232, height: 28), p.bar)
}

/// One speech bubble whose tail is a rope tied in a loop.
func drawLoop(_ c: Canvas) {
    let p = c.palette
    let rect = CGRect(x: 170, y: 180, width: 684, height: 410)
    c.stroke(c.bubble(rect, radius: 96), p.ink)
    c.text("Aa", size: 130, color: p.ink, origin: CGPoint(x: 254, y: 262))
    c.bar(CGRect(x: 254, y: 432, width: 112, height: 30), p.bar)
    c.bar(CGRect(x: 386, y: 424, width: 170, height: 46), p.clay)
    c.bar(CGRect(x: 576, y: 432, width: 190, height: 30), p.bar)
    c.bar(CGRect(x: 254, y: 494, width: 330, height: 30), p.bar)

    let down = CGMutablePath()
    down.move(to: CGPoint(x: 330, y: rect.maxY))
    down.addCurve(to: CGPoint(x: 430, y: 860), control1: CGPoint(x: 330, y: 760), control2: CGPoint(x: 350, y: 860))
    down.addCurve(to: CGPoint(x: 520, y: 760), control1: CGPoint(x: 490, y: 860), control2: CGPoint(x: 520, y: 820))
    let back = CGMutablePath()
    back.move(to: CGPoint(x: 520, y: 760))
    back.addCurve(to: CGPoint(x: 250, y: 790), control1: CGPoint(x: 520, y: 650), control2: CGPoint(x: 330, y: 650))
    c.stroke(down, p.clay)
    c.stroke(back, p.clay)
    c.cross(at: CGPoint(x: 333, y: 705), over: back, color: p.clay, reach: 50)
}

/// A word card with a ribbon tied round it in a bow.
func drawTied(_ c: Canvas) {
    let p = c.palette
    let card = CGRect(x: 180, y: 340, width: 664, height: 420)
    c.outline(card, radius: 56, color: p.ink)
    c.text("Aa", size: 126, color: p.ink, origin: CGPoint(x: 252, y: 420))
    c.bar(CGRect(x: 252, y: 576, width: 90, height: 30), p.bar)
    c.bar(CGRect(x: 362, y: 568, width: 150, height: 46), p.clay)
    c.bar(CGRect(x: 252, y: 638, width: 240, height: 30), p.bar)

    let x: CGFloat = 664
    let band = CGMutablePath()
    band.move(to: CGPoint(x: x, y: card.minY - 10))
    band.addLine(to: CGPoint(x: x, y: card.maxY + 10))
    c.stroke(band, p.clay)
    c.cross(at: CGPoint(x: x, y: card.maxY), over: band, color: p.clay, reach: 40)

    let knot = CGPoint(x: x, y: card.minY - 12)
    let leftLoop = CGMutablePath()
    leftLoop.move(to: knot)
    leftLoop.addCurve(to: knot, control1: CGPoint(x: x - 200, y: knot.y - 170), control2: CGPoint(x: x - 210, y: knot.y + 40))
    let rightLoop = CGMutablePath()
    rightLoop.move(to: knot)
    rightLoop.addCurve(to: knot, control1: CGPoint(x: x + 200, y: knot.y - 170), control2: CGPoint(x: x + 210, y: knot.y + 40))
    let tails = CGMutablePath()
    tails.move(to: knot); tails.addLine(to: CGPoint(x: x - 70, y: knot.y + 130))
    tails.move(to: knot); tails.addLine(to: CGPoint(x: x + 80, y: knot.y + 120))
    c.overlay([tails.copy(strokingWithWidth: c.line, lineCap: .round, lineJoin: .round, miterLimit: 10)], fill: p.clay, gap: 16)
    c.overlay([leftLoop.copy(strokingWithWidth: c.line, lineCap: .round, lineJoin: .round, miterLimit: 10),
               rightLoop.copy(strokingWithWidth: c.line, lineCap: .round, lineJoin: .round, miterLimit: 10)], fill: p.clay, gap: 16)
    c.ctx.setFillColor(p.clay)
    c.ctx.fillEllipse(in: CGRect(x: x - 30, y: knot.y - 28, width: 60, height: 56))
}

/// The knot mark from the app (`KnotMark` in Theme.swift), as the icon: two linked rings, the word
/// (ink) and its echo (clay). The word passes over at the top crossing, the echo at the bottom, with
/// a real gap (cleared, not painted) so it reads on any background. `weight` is the line width as
/// a share of the ring's radius; `tilt` turns the pair, in degrees.
func drawKnot(_ c: Canvas, weight: CGFloat = 0.3, radius: CGFloat = 214, tilt: CGFloat = 0) {
    let p = c.palette
    // Paper with a faint fall of light from the top; the tinted icon stays flat for the system.
    if let top = p.paperTop {
        let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [top, p.paper] as CFArray, locations: [0, 1])!
        c.ctx.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 0), end: CGPoint(x: 512, y: 1024), options: [])
    }
    let line = radius * weight
    let offset = radius * 0.95
    let margin = line * 0.42
    // The rings on their own transparent layer, so the gaps can be cut out of it.
    let layer = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    layer.translateBy(x: 512, y: 512)
    layer.rotate(by: tilt * .pi / 180)
    layer.setLineCap(.butt)
    let word = CGPoint(x: -offset / 2, y: 0)
    let echo = CGPoint(x: offset / 2, y: 0)
    // Where the rings cross, as an angle on the word's ring (y up in this layer).
    let crossing = acos((offset / 2) / radius)
    // The angle between the rings where they cross decides how long a gap must run.
    let between = acos(1 - (offset * offset) / (2 * radius * radius))
    // Long enough that each gap's square ends lie well clear of the ring passing under.
    let span = ((line / 2) / sin(between) + (line / 2 + margin) / tan(between) + line / 2) / radius

    func arc(_ center: CGPoint, _ from: CGFloat, _ to: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.addArc(center: center, radius: radius, startAngle: from, endAngle: to, clockwise: false)
        return path
    }
    func stroke(_ path: CGPath, _ color: CGColor) {
        layer.setStrokeColor(color)
        layer.setLineWidth(line)
        layer.addPath(path)
        layer.strokePath()
    }
    /// Clears a margin around the ring passing over (`over`), only inside the ring passing under,
    /// so the over ring is never cut and redrawn: no seams.
    func cut(around over: CGPath, inside under: CGPath) {
        layer.saveGState()
        layer.addPath(under.copy(strokingWithWidth: line + 2, lineCap: .butt, lineJoin: .round, miterLimit: 10))
        layer.clip()
        layer.setBlendMode(.clear)
        layer.addPath(over.copy(strokingWithWidth: line + margin * 2, lineCap: .butt, lineJoin: .round, miterLimit: 10))
        layer.fillPath()
        layer.restoreGState()
    }
    let wordRing = arc(word, 0, 2 * .pi)
    let echoRing = arc(echo, 0, 2 * .pi)
    // Bottom crossing: the echo passes over the word.
    stroke(wordRing, p.ink)
    cut(around: arc(echo, .pi + crossing - span, .pi + crossing + span), inside: wordRing)
    stroke(echoRing, p.clay)
    // Top crossing: the word passes over its echo.
    let top = arc(word, crossing - span, crossing + span)
    cut(around: top, inside: echoRing)
    stroke(top, p.ink)

    // The canvas draws top-down; the layer is y-up, so it lands as drawn.
    c.ctx.saveGState()
    c.ctx.translateBy(x: 0, y: 1024)
    c.ctx.scaleBy(x: 1, y: -1)
    c.ctx.draw(layer.makeImage()!, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
    c.ctx.restoreGState()
}

func write(_ image: CGImage, to path: String) {
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
}

let arguments = CommandLine.arguments
let variant = arguments.count > 1 ? arguments[1] : "knot"
let outDir = arguments.count > 2 ? arguments[2] : "ios/Echoknot/Assets.xcassets/AppIcon.appiconset"
for appearance in Appearance.allCases {
    let canvas = Canvas(palette: .of(appearance))
    switch variant {
    case "book": drawBook(canvas)
    case "card": drawCard(canvas)
    case "loop": drawLoop(canvas)
    case "tied": drawTied(canvas)
    case "links": drawLinks(canvas)
    case "knot-light": drawKnot(canvas, weight: 0.2)
    case "knot-heavy": drawKnot(canvas, weight: 0.4, radius: 200)
    case "knot-tilt": drawKnot(canvas, tilt: 30)
    default: drawKnot(canvas)
    }
    write(canvas.ctx.makeImage()!, to: "\(outDir)/AppIcon-\(appearance.rawValue).png")
}
print("Wrote \(variant) icon to \(outDir)")
