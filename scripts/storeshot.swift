import AppKit

// Composes an App Store screenshot: one headline on Echoknot's paper colour, above a Simulator
// capture with the device's corner radius and a soft shadow. Default 1320×2868 (6.9" iPhone);
// pass 1206 2622 for the 6.3" iPhone slot and 2064 2752 for the 13" iPad slot.
//
//   swift scripts/storeshot.swift <capture.png> <out.png> <headline> [width height]
//
// Captures come from `xcrun simctl io <device> screenshot` with the status bar at 9:41 and
// example words only (docs/APP_STORE.md).
let args = CommandLine.arguments
guard args.count == 4 || args.count == 6, let capture = NSImage(contentsOf: URL(fileURLWithPath: args[1])) else {
    print("usage: storeshot.swift <capture.png> <out.png> <headline> [width height]")
    exit(2)
}
let out = URL(fileURLWithPath: args[2])
let headline = args[3]
let W: CGFloat = args.count == 6 ? CGFloat(Double(args[4])!) : 1320
let H: CGFloat = args.count == 6 ? CGFloat(Double(args[5])!) : 2868
let k = W / 1320

// No alpha channel: App Store Connect refuses screenshots with one.
let cg = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0,
                   space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: false)

func rgb(_ v: UInt32) -> NSColor {
    NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1)
}
// Theme.swift: paper 0xF7F3EC (a shade deeper here so the screen stands out), ink 0x231C17.
rgb(0xEDE6DA).setFill()
NSRect(x: 0, y: 0, width: W, height: H).fill()

let centred = NSMutableParagraphStyle()
centred.alignment = .center
centred.lineSpacing = 6 * k
let head = NSAttributedString(string: headline, attributes: [
    .font: NSFont.systemFont(ofSize: 84 * k, weight: .medium),
    .foregroundColor: rgb(0x231C17),
    .paragraphStyle: centred,
    .kern: -0.8 * k,
])
let textWidth = W - 200 * k
let headRect = head.boundingRect(with: NSSize(width: textWidth, height: 400), options: [.usesLineFragmentOrigin])
let top: CGFloat = 190 * k
head.draw(with: NSRect(x: 100 * k, y: H - top - headRect.height, width: textWidth, height: headRect.height),
          options: [.usesLineFragmentOrigin])

let textBottom = top + headRect.height + 110 * k
let available = H - textBottom - 120 * k
let scale = min((W - 240 * k) / capture.size.width, available / capture.size.height)
let size = NSSize(width: capture.size.width * scale, height: capture.size.height * scale)
let frame = NSRect(x: (W - size.width) / 2, y: H - textBottom - size.height, width: size.width, height: size.height)
// iPhone screens round at about 62 pt on a 440 pt width; iPad screens at about 18 pt.
let isPad = capture.size.height / capture.size.width < 1.6
let radius = isPad ? 18 * scale * (capture.size.width / 834) * 2 : 62 * scale * (capture.size.width / 440)
let shape = NSBezierPath(roundedRect: frame, xRadius: radius, yRadius: radius)

NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.12)
shadow.shadowBlurRadius = 70 * k
shadow.shadowOffset = NSSize(width: 0, height: -28 * k)
shadow.set()
NSColor.white.setFill()
shape.fill()
NSGraphicsContext.restoreGraphicsState()

NSGraphicsContext.saveGraphicsState()
shape.addClip()
capture.draw(in: frame)
NSGraphicsContext.restoreGraphicsState()
NSGraphicsContext.restoreGraphicsState()

let image = cg.makeImage()!
let rep = NSBitmapImageRep(cgImage: image)
try! rep.representation(using: .png, properties: [:])!.write(to: out)
print("Wrote \(out.path)")
