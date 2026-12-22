import SwiftUI
import UIKit

/// The photo, to pinch and pan, with its words lit: everything but the text is dimmed, words
/// already in the wordbook are marked, and the picked one is outlined. A tap finds the nearest word,
/// so small print needs no aim. Each word is a button to VoiceOver.
struct PhotoCanvas: UIViewRepresentable {
    let image: UIImage
    var text: PhotoText?
    var saved: [PhotoText.Token.ID: String]
    var picked: PhotoText.Token.ID?
    let pick: (PhotoText.Token.ID?) -> Void

    func makeUIView(context: Context) -> PhotoScrollView { PhotoScrollView(image: image) }

    func updateUIView(_ view: PhotoScrollView, context: Context) {
        view.pick = pick
        view.show(text: text, saved: saved, picked: picked)
    }
}

final class PhotoScrollView: UIScrollView, UIScrollViewDelegate {
    var pick: (PhotoText.Token.ID?) -> Void = { _ in }

    private let page: PhotoPageView
    private var fittedSize: CGSize = .zero

    init(image: UIImage) {
        page = PhotoPageView(image: image)
        super.init(frame: .zero)
        backgroundColor = .clear
        delegate = self
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        contentInsetAdjustmentBehavior = .always
        addSubview(page)
        contentSize = page.bounds.size
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
        page.pick = { [weak self] in self?.pick($0) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) isn't used") }

    func show(text: PhotoText?, saved: [PhotoText.Token.ID: String], picked: PhotoText.Token.ID?) {
        let newlyPicked = picked != nil && picked != page.picked
        page.show(text: text, saved: saved, picked: picked)
        if newlyPicked { reveal() }
    }

    /// Brings the picked word clear of the bars once they have taken their new size.
    private func reveal() {
        DispatchQueue.main.async { [self] in
            guard let frame = page.pickedFrame else { return }
            let slack = 24 / zoomScale
            scrollRectToVisible(page.convert(frame.insetBy(dx: -slack, dy: -slack), to: self), animated: !UIAccessibility.isReduceMotionEnabled)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Fit the photo when the page opens and when it turns, not when the bar below it grows.
        if bounds.size != fittedSize, bounds.width > 0 {
            fittedSize = bounds.size
            fit()
        }
        center()
    }

    private func fit() {
        let photo = page.bounds.size
        let room = bounds.inset(by: safeAreaInsets).size
        guard photo.width > 0, photo.height > 0, room.width > 0, room.height > 0 else { return }
        let scale = min(room.width / photo.width, room.height / photo.height)
        minimumZoomScale = scale
        maximumZoomScale = max(scale * 6, 1.5)
        zoomScale = scale
    }

    /// A photo smaller than the page sits in its middle.
    private func center() {
        let room = bounds.inset(by: adjustedContentInset).size
        let x = max(0, (room.width - contentSize.width) / 2), y = max(0, (room.height - contentSize.height) / 2)
        let origin = CGPoint(x: x, y: y)
        if page.frame.origin != origin { page.frame.origin = origin }
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { page }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        page.scale = zoomScale
        center()
    }

    @objc private func tapped(_ tap: UITapGestureRecognizer) {
        pick(page.token(at: tap.location(in: page), reach: 22 / zoomScale))
    }
}

/// The photo at its own size, one point to the pixel, and its marks.
private final class PhotoPageView: UIView {
    var pick: (PhotoText.Token.ID?) -> Void = { _ in }
    private(set) var picked: PhotoText.Token.ID?

    /// How large the photo is shown, so outlines keep their width on screen.
    var scale: CGFloat = 1 { didSet { if scale != oldValue { pickedLayer.lineWidth = 3 / scale } } }

    private let dimLayer = CAShapeLayer()
    private let savedLayer = CALayer()
    /// One layer for each saved word, kept while it stays saved.
    private var marks: [PhotoText.Token.ID: CALayer] = [:]
    private let photo: CGImage?
    private let pickedLayer = CAShapeLayer()
    private var text: PhotoText?
    private var saved: [PhotoText.Token.ID: String] = [:]

    init(image: UIImage) {
        photo = image.cgImage
        super.init(frame: CGRect(origin: .zero, size: image.size))
        let picture = UIImageView(image: image)
        picture.frame = bounds
        addSubview(picture)
        // The photo looks the same in light and dark, and so do its marks.
        dimLayer.fillColor = UIColor.black.withAlphaComponent(0.4).cgColor
        pickedLayer.fillColor = UIColor.clear.cgColor
        pickedLayer.strokeColor = Self.clay.cgColor
        for mark in [dimLayer, savedLayer, pickedLayer] {
            mark.frame = bounds
            layer.addSublayer(mark)
        }
        dimLayer.opacity = 0
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) isn't used") }

    var pickedFrame: CGRect? {
        guard let token = text?.tokens.first(where: { $0.id == picked }) else { return nil }
        return Self.path(token.boxes, outset: 0).boundingBoxOfPath
    }

    func token(at point: CGPoint, reach: CGFloat) -> PhotoText.Token.ID? {
        text?.token(at: point, reach: reach)?.id
    }

    func show(text newText: PhotoText?, saved newSaved: [PhotoText.Token.ID: String], picked newPicked: PhotoText.Token.ID?) {
        let arrived = text == nil && newText != nil
        guard arrived || newSaved != saved || newPicked != picked else { return }
        text = newText
        saved = newSaved
        picked = newPicked
        guard let text else { return }
        if arrived, !text.lines.isEmpty {
            // Lines are joined into one shape first: two that touch must both stay lit.
            let lit = text.lines.reduce(CGPath(rect: .zero, transform: nil)) { $0.union(Self.path([$1], outset: 0.12)) }
            dimLayer.path = CGPath(rect: bounds, transform: nil).subtracting(lit)
            dimLayer.opacity = 1
            fadeIn(dimLayer)
        }
        for (id, mark) in marks where saved[id] == nil {
            mark.removeFromSuperlayer()
            marks[id] = nil
        }
        for token in text.tokens where saved[token.id] != nil && marks[token.id] == nil {
            let mark = highlighted(token.boxes)
            marks[token.id] = mark
            savedLayer.addSublayer(mark)
            fadeIn(mark)
        }
        pickedLayer.path = Self.path(text.tokens.first { $0.id == picked }?.boxes ?? [], outset: 0.16)
        accessibilityElements = text.tokens.map(element)
    }

    private static let light = UITraitCollection(userInterfaceStyle: .light)
    private static let clay = UIColor(Color.clay).resolvedColor(with: light)

    /// The word gone over with a highlighter: the paper takes the color and the letters stay as
    /// they are. Light letters on a dark sign get their ground lifted instead.
    private func highlighted(_ boxes: [PhotoText.Box]) -> CALayer {
        let shape = Self.path(boxes, outset: 0.08)
        let frame = shape.boundingBoxOfPath.integral
        let mark = CALayer()
        mark.frame = frame
        guard let part = photo?.cropping(to: frame) else { return mark }
        // Cropping stops at the photo's edge, so the part may start later than the mark.
        let place = CGRect(x: max(0, -frame.minX), y: max(0, -frame.minY), width: CGFloat(part.width), height: CGFloat(part.height))
        let isDark = Self.brightness(of: part) < 0.5
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        mark.contents = UIGraphicsImageRenderer(size: frame.size, format: format).image { context in
            context.cgContext.translateBy(x: -frame.minX, y: -frame.minY)
            context.cgContext.addPath(shape)
            context.cgContext.clip()
            context.cgContext.translateBy(x: frame.minX, y: frame.minY)
            UIImage(cgImage: part).draw(in: place)
            (isDark ? Self.clay : Self.marker).setFill()
            UIRectFillUsingBlendMode(CGRect(origin: .zero, size: frame.size), isDark ? .screen : .multiply)
        }.cgImage
        return mark
    }

    /// `highlight`, deep enough to show on paper that is itself warm.
    private static let marker = UIColor(red: 0.95, green: 0.72, blue: 0.48, alpha: 1)

    private static func brightness(of image: CGImage) -> CGFloat {
        var pixel: [UInt8] = [0, 0, 0, 0]
        guard let context = CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return 1 }
        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return (0.299 * CGFloat(pixel[0]) + 0.587 * CGFloat(pixel[1]) + 0.114 * CGFloat(pixel[2])) / 255
    }

    private func fadeIn(_ mark: CALayer) {
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0
        fade.toValue = 1
        fade.duration = 0.4
        fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
        mark.add(fade, forKey: "fade")
    }

    /// Rounded boxes, a little larger than the text by a share of its height.
    private static func path(_ boxes: [PhotoText.Box], outset: CGFloat) -> CGPath {
        let path = CGMutablePath()
        for box in boxes {
            let margin = box.size.height * outset
            let rect = CGRect(x: -box.size.width / 2, y: -box.size.height / 2, width: box.size.width, height: box.size.height)
                .insetBy(dx: -margin, dy: -margin)
            let radius = min(rect.width, rect.height) * 0.22
            path.addRoundedRect(
                in: rect, cornerWidth: radius, cornerHeight: radius,
                transform: CGAffineTransform(translationX: box.center.x, y: box.center.y).rotated(by: box.angle)
            )
        }
        return path
    }

    private func element(for token: PhotoText.Token) -> UIAccessibilityElement {
        let element = WordElement(accessibilityContainer: self)
        element.accessibilityLabel = token.word
        element.accessibilityTraits = token.id == picked ? [.button, .selected] : .button
        element.accessibilityValue = saved[token.id] == nil ? nil : String(localized: "Saved")
        element.accessibilityFrameInContainerSpace = Self.path(token.boxes, outset: 0).boundingBoxOfPath
        element.activate = { [weak self] in self?.pick(token.id) }
        return element
    }

    private final class WordElement: UIAccessibilityElement {
        var activate: () -> Void = {}

        override func accessibilityActivate() -> Bool {
            activate()
            return true
        }
    }
}
