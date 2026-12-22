import UIKit
import Vision

/// Reads the text in a photo with the system's recognizer. The photo never leaves the device.
enum PhotoReader {
    /// The longest side read: enough for a page of small print.
    private static let longestSide: CGFloat = 2600

    /// The photo upright, one pixel to the point, no larger than it's read at.
    static func prepared(_ image: UIImage) -> UIImage {
        let pixels = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let scale = min(1, longestSide / max(pixels.width, pixels.height, 1))
        let size = CGSize(width: (pixels.width * scale).rounded(), height: (pixels.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// The words in a prepared photo.
    static func read(_ image: UIImage, language: LearningLanguage) async throws -> PhotoText {
        guard let picture = image.cgImage else { throw CocoaError(.fileReadCorruptFile) }
        return try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            let supported = (try? request.supportedRecognitionLanguages()) ?? []
            if let known = recognitionLanguage(for: language, supported: supported) {
                // Signs and menus mix in English, which the other scripts' readers handle.
                request.recognitionLanguages = language.usesLatinScript ? [known] : [known, "en-US"]
            } else {
                // Older systems' readers don't know Dutch, Norwegian or Swedish. Those of languages
                // in the same letters do, as long as nothing is "corrected" to their own words.
                request.recognitionLanguages = ["de-DE", "fr-FR", "en-US"].filter(supported.contains)
                request.usesLanguageCorrection = false
            }
            try VNImageRequestHandler(cgImage: picture).perform([request])

            let size = CGSize(width: picture.width, height: picture.height)
            let lines = (request.results ?? []).compactMap { line -> PhotoText.Line? in
                guard let text = line.topCandidates(1).first, !text.string.isEmpty else { return nil }
                return PhotoText.Line(text: text.string, box: PhotoText.Box(line, in: size)) { range in
                    (try? text.boundingBox(for: range)).flatMap { $0 }.map { PhotoText.Box($0, in: size) }
                }
            }
            return PhotoText(lines: lines, language: language)
        }.value
    }

    /// The reader's own tag for a language ("nl-NL"), if it knows it.
    static func recognitionLanguage(for language: LearningLanguage, supported: [String]) -> String? {
        if supported.contains(language.rawValue) { return language.rawValue }
        let tags = language == .norwegian ? ["nb", "no"] : [language.rawValue]
        return tags.lazy.compactMap { tag in supported.first { $0.hasPrefix(tag + "-") } }.first
    }
}

private extension PhotoText.Box {
    /// From Vision's corners: 0 to 1, from the bottom left.
    init(_ rectangle: VNRectangleObservation, in size: CGSize) {
        func point(_ corner: CGPoint) -> CGPoint { CGPoint(x: corner.x * size.width, y: (1 - corner.y) * size.height) }
        let topLeft = point(rectangle.topLeft), topRight = point(rectangle.topRight)
        let bottomLeft = point(rectangle.bottomLeft), bottomRight = point(rectangle.bottomRight)
        self.init(
            center: CGPoint(
                x: (topLeft.x + topRight.x + bottomLeft.x + bottomRight.x) / 4,
                y: (topLeft.y + topRight.y + bottomLeft.y + bottomRight.y) / 4
            ),
            size: CGSize(
                width: hypot(topRight.x - topLeft.x, topRight.y - topLeft.y),
                height: hypot(bottomLeft.x - topLeft.x, bottomLeft.y - topLeft.y)
            ),
            angle: atan2(topRight.y - topLeft.y, topRight.x - topLeft.x)
        )
    }
}
