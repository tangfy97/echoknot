import Foundation
import UIKit

/// Export to JSON or PDF, and import from JSON (this app's v3 export or the 1.x v2 export).
enum LibraryTransfer {
    static let formatV3 = "echoknot.export.v3"

    struct ExportFile: Codable {
        var format: String
        var exportedAt: Date
        var knots: [Knot]
        var echoes: [Echo]
        var preferences: Preferences?
    }

    enum ImportError: LocalizedError, Equatable {
        case unreadable

        var errorDescription: String? {
            String(localized: "This file isn't an Echoknot export.")
        }
    }

    struct ImportSummary: Equatable {
        var knots: Int
        var echoes: Int
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return encoder
    }()

    // MARK: Export

    static func exportJSON(knots: [Knot], echoes: [Echo], preferences: Preferences, now: Date = .now) throws -> Data {
        try encoder.encode(ExportFile(format: formatV3, exportedAt: now, knots: knots, echoes: echoes, preferences: preferences))
    }

    /// Writes an export into a temporary file named for today and returns its URL.
    static func writeTemporaryFile(_ data: Data, fileExtension: String, now: Date = .now) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("echoknot-exports", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let day = now.formatted(.iso8601.year().month().day())
        let url = folder.appendingPathComponent("Echoknot \(day).\(fileExtension)")
        try data.write(to: url, options: .atomic)
        return url
    }

    static func exportPDF(knots: [Knot]) -> Data {
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        let margin: CGFloat = 48
        let width = page.width - margin * 2
        let title: [NSAttributedString.Key: Any] = [.font: UIFont.preferredFont(forTextStyle: .title1)]
        let word: [NSAttributedString.Key: Any] = [.font: UIFont.preferredFont(forTextStyle: .headline)]
        let body: [NSAttributedString.Key: Any] = [
            .font: UIFont.preferredFont(forTextStyle: .subheadline),
            .foregroundColor: UIColor.darkGray,
        ]

        var blocks: [(String, [NSAttributedString.Key: Any], CGFloat)] = [("Echoknot", title, 16)]
        for knot in knots {
            blocks.append(("\(knot.displayWord) — \(knot.translation)", word, 2))
            if let example = knot.example {
                blocks.append((example, body, 2))
            }
            if let context = knot.context {
                blocks.append((context, body, 2))
            }
            blocks[blocks.count - 1].2 = 12
        }

        return UIGraphicsPDFRenderer(bounds: page).pdfData { context in
            context.beginPage()
            var y = margin
            for (text, attributes, spacing) in blocks {
                let string = NSString(string: text)
                let height = ceil(string.boundingRect(
                    with: CGSize(width: width, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attributes,
                    context: nil
                ).height)
                if y + height > page.height - margin {
                    context.beginPage()
                    y = margin
                }
                string.draw(with: CGRect(x: margin, y: y, width: width, height: height), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attributes, context: nil)
                y += height + spacing
            }
        }
    }

    /// Knots with a meaning, as a CSV file Anki imports into an "Echoknot" deck: word on the
    /// front, meaning on the back, then example, its meaning and where the word was met.
    static func exportAnki(knots: [Knot]) -> Data {
        func field(_ value: String?) -> String {
            let text = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard text.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else { return text }
            return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        func tag(_ value: String) -> String {
            value.trimmingCharacters(in: .whitespacesAndNewlines)
                .components(separatedBy: .whitespaces).filter { !$0.isEmpty }.joined(separator: "_")
        }

        var lines = [
            "#separator:Comma",
            "#html:false",
            "#deck:Echoknot",
            "#columns:Word,Meaning,Example,Example meaning,Where,Tags",
            "#tags column:6",
        ]
        for knot in knots where !knot.isDeleted && !knot.needsMeaning {
            let tags = (["echoknot", knot.language.rawValue] + knot.tags.map(tag)).filter { !$0.isEmpty }
            lines.append([
                knot.displayWord, knot.translation, knot.example, knot.exampleTranslation, knot.context,
                tags.joined(separator: " "),
            ].map(field).joined(separator: ","))
        }
        return Data((lines.joined(separator: "\n") + "\n").utf8)
    }

    // MARK: Import

    /// Reads an export. Records keep their ids and versions, so importing twice changes nothing.
    static func read(_ data: Data, fallbackLanguage: LearningLanguage) throws -> (knots: [Knot], echoes: [Echo]) {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let file = try? decoder.decode(ExportFile.self, from: data), file.format == formatV3 {
            return (file.knots, file.echoes)
        }
        if let legacy = try? JSONDecoder().decode(LegacyExport.self, from: data), legacy.format.hasPrefix("echoknot.export") {
            return legacy.records(fallbackLanguage: fallbackLanguage)
        }
        throw ImportError.unreadable
    }

    /// The 1.x export (`echoknot.export.v2`).
    private struct LegacyExport: Decodable {
        struct LegacyKnot: Decodable {
            let id: String
            let language: String
            let word: String
            let translation: String
            let sampleUsage: String?
            let sampleUsageTranslation: String?
            let context: String?
            let tags: [String]?
            let capturedAtMs: Int64
            let aiContext: WordEntry.AIExpansion?
        }

        struct LegacyEcho: Decodable {
            let id: String
            let language: String
            let sourceStory: String
            let englishStory: String
            let selectedWordIDs: [String]
            let selectedWords: [String]
            let createdAtMs: Int64
        }

        struct Echoes: Decodable {
            let recent: [LegacyEcho]
            let favorites: [LegacyEcho]
        }

        let format: String
        let knots: [LegacyKnot]
        let echoes: Echoes?

        func records(fallbackLanguage: LearningLanguage) -> (knots: [Knot], echoes: [Echo]) {
            let knots = self.knots.map { old -> Knot in
                let created = Date(millis: old.capturedAtMs)
                let details = KnotDetails(
                    exampleClauses: old.aiContext?.exampleClauses ?? [],
                    etymology: old.aiContext?.etymology?.nilIfEmpty,
                    synonyms: old.aiContext?.synonyms ?? []
                )
                let language = LearningLanguage(legacyName: old.language) ?? fallbackLanguage
                return Knot(
                    id: old.id,
                    word: old.word,
                    language: language,
                    translation: old.translation == "..." ? "" : old.translation,
                    example: old.sampleUsage?.nilIfEmpty,
                    exampleTranslation: old.sampleUsageTranslation?.nilIfEmpty,
                    context: old.context?.nilIfEmpty,
                    tags: old.tags ?? [],
                    grammar: old.aiContext?.grammar?.normalized(for: language),
                    details: details.isEmpty ? nil : details,
                    createdAt: created
                )
            }
            let favoriteIDs = Set(echoes?.favorites.map(\.id) ?? [])
            var seen = Set<String>()
            let echoes = ((self.echoes?.favorites ?? []) + (self.echoes?.recent ?? [])).compactMap { old -> Echo? in
                guard seen.insert(old.id).inserted else { return nil }
                return Echo(
                    id: old.id,
                    language: LearningLanguage(legacyName: old.language) ?? fallbackLanguage,
                    story: old.sourceStory,
                    translation: old.englishStory,
                    knotIDs: old.selectedWordIDs,
                    words: old.selectedWords,
                    isFavorite: favoriteIDs.contains(old.id),
                    createdAt: Date(millis: old.createdAtMs)
                )
            }
            return (knots, echoes)
        }
    }
}

extension LibraryStore {
    /// Imports an export file. Only records newer than what is here are applied.
    func importExport(_ data: Data) throws -> LibraryTransfer.ImportSummary {
        let records = try LibraryTransfer.read(data, fallbackLanguage: preferences.learningLanguage)
        let before = (knots.count, echoes.count)
        merge(knots: records.knots, echoes: records.echoes, preferences: nil, markDirty: true)
        return .init(knots: max(0, knots.count - before.0), echoes: max(0, echoes.count - before.1))
    }
}
