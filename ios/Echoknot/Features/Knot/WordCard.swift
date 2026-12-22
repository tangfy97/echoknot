import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// A word as a picture to share: a page from the wordbook with the word, its meaning and its
/// sentence. Drawn when it's shared, always on light paper.
struct WordCard: Transferable {
    let knot: Knot

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { card in
            guard let data = await card.png() else { throw CocoaError(.fileWriteUnknown) }
            return data
        }
        .suggestedFileName { "\($0.knot.word).png" }
    }

    @MainActor
    func png() -> Data? {
        let renderer = ImageRenderer(content: WordCardView(knot: knot)
            .environment(\.colorScheme, .light)
            // A picture has one size, whatever the text size of the phone that made it.
            .environment(\.dynamicTypeSize, .large))
        renderer.scale = 3
        renderer.isOpaque = true
        return renderer.uiImage?.pngData()
    }
}

struct WordCardView: View {
    let knot: Knot

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            Text(knot.displayWord)
                .font(.knotTitle)
                .foregroundStyle(Color.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            Text(knot.translation)
                .font(.title3)
                .foregroundStyle(Color.muted)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .padding(.top, 6)
            if let example = knot.example?.nilIfEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Highlight.text(example, terms: knot.textForms)
                        .markedWords()
                        .font(.reading)
                        .foregroundStyle(Color.ink)
                        .lineSpacing(5)
                        .lineLimit(5)
                    if let translation = knot.exampleTranslation?.nilIfEmpty {
                        Text(translation)
                            .font(.subheadline)
                            .foregroundStyle(Color.muted)
                            .lineLimit(3)
                    }
                }
                .minimumScaleFactor(0.7)
                .padding(.top, 28)
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                KnotMark(height: 18)
                Text(verbatim: "Echoknot")
                    .font(.system(.footnote, design: .serif).weight(.semibold))
                    .foregroundStyle(Color.ink)
            }
        }
        .padding(32)
        .frame(width: 360, height: 450, alignment: .leading)
        .background(Color.paper)
    }
}
