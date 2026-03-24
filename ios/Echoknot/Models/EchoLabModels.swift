import Foundation

enum EchoLabSourceKind: String, Codable, CaseIterable, Sendable {
    case text
    case url
    case audio
}

enum EchoLabCEFR: String, Codable, CaseIterable, Sendable {
    case a2 = "A2"
    case b1 = "B1"
    case b2 = "B2"
    case c1 = "C1"
}

struct EchoLabRequest: Codable, Equatable, Sendable {
    var sourceKind: EchoLabSourceKind
    var sentenceCount: Int
    var cefr: EchoLabCEFR
    var topic: String
    var createdAt: Int64
}

struct EchoLabSentence: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var dutch: String
    var english: String
    var cefr: EchoLabCEFR
    var topic: String
    /// Only metadata for clipping. Raw source audio path is intentionally not persisted.
    var clipStartSec: Double?
    var clipEndSec: Double?
    var createdAt: Int64

    var fingerprint: String {
        let normalizedDutch = dutch
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        let normalizedEnglish = english
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        return "\(normalizedDutch)|\(normalizedEnglish)"
    }

    func normalizedForLearning() -> EchoLabSentence? {
        guard
            let cleanedDutch = Self.sanitizedText(dutch, strict: true),
            let cleanedEnglish = Self.sanitizedText(english, strict: false)
        else {
            return nil
        }

        var cleaned = self
        cleaned.dutch = cleanedDutch
        cleaned.english = cleanedEnglish
        return cleaned
    }

    static func sanitizedText(_ raw: String, strict: Bool) -> String? {
        var text = raw
            .replacingOccurrences(of: "(?is)<[^>]+>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "[\\r\\n\\t]+", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        text = decodeHTMLEntities(text)
        text = text
            .replacingOccurrences(of: "“", with: "\"")
            .replacingOccurrences(of: "”", with: "\"")
            .replacingOccurrences(of: "’", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !text.isEmpty, text.contains(where: \.isLetter) else {
            return nil
        }

        let lowered = text.lowercased()
        if strict, ["p", "br", "span", "div", "li"].contains(lowered) {
            return nil
        }
        if strict, text.count < 4 {
            return nil
        }
        return text
    }

    private static func decodeHTMLEntities(_ text: String) -> String {
        var decoded = text
        let replacements: [String: String] = [
            "&nbsp;": " ",
            "&amp;": "&",
            "&quot;": "\"",
            "&apos;": "'",
            "&#39;": "'",
            "&lt;": "<",
            "&gt;": ">",
            "&euro;": "€"
        ]
        for (entity, value) in replacements {
            decoded = decoded.replacingOccurrences(of: entity, with: value)
        }
        return decoded
    }
}

struct EchoLabRun: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var request: EchoLabRequest
    var sentences: [EchoLabSentence]
    var createdAt: Int64
}

struct EchoLabLibraryItem: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var sentence: EchoLabSentence
    var savedAt: Int64
}

struct EchoLabAudioSegment: Codable, Equatable, Sendable {
    var id: String
    var text: String
    var startSec: Double
    var endSec: Double
}

struct EchoLabTranscript: Codable, Equatable, Sendable {
    var transcript: String
    var segments: [EchoLabAudioSegment]
}

struct EchoLabWordInsight: Equatable, Sendable {
    var lemma: String
    var englishGloss: String
    var contextExample: String
}

struct EchoLabKnotBridge {
    let hasKnot: (_ lemma: String) -> Bool
    let addKnot: (
        _ sentenceId: String,
        _ wordSurface: String,
        _ lemma: String,
        _ translation: String,
        _ sourceContext: String
    ) -> Bool
}
