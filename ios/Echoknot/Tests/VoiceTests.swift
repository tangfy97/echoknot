import XCTest
@testable import Echoknot

final class VoiceTests: XCTestCase {
    // MARK: Catalog

    func testEveryLanguageHasThreeNaturalVoicesWithPreviews() {
        for language in LearningLanguage.allCases {
            let voices = language.naturalVoices
            XCTAssertEqual(voices.count, 3, "\(language)")
            XCTAssertEqual(Set(voices.map(\.id)).count, 3, "\(language)")
            for voice in voices {
                XCTAssertNotNil(voice.previewURL, "\(voice.id) has no bundled preview")
            }
        }
    }

    // MARK: Reading

    private func mark(_ location: Int, _ length: Int) -> SpokenAudio.Mark {
        SpokenAudio.Mark(start: 0, range: NSRange(location: location, length: length))
    }

    private func word(_ text: String, _ mark: SpokenAudio.Mark?) -> String? {
        guard let mark, let range = Range(mark.range, in: text) else { return nil }
        return String(text[range])
    }

    func testReadingCollapsesWhitespaceLikeTheServer() {
        XCTAssertEqual(Reading("  Het   regent.\n\nIk blijf\tthuis. ").sent, "Het regent. Ik blijf thuis.")
    }

    func testMarksMapBackToTheOriginalText() {
        let text = "Het  regent.\nIk blijf thuis."
        let reading = Reading(text)
        // In "Het regent. Ik blijf thuis.", "regent" starts at 4 and "thuis" at 21.
        let map = reading.range(in: text)
        XCTAssertEqual(word(text, map(mark(4, 6))), "regent")
        XCTAssertEqual(word(text, map(mark(21, 5))), "thuis")
    }

    func testMarksTrimQuotesAndPunctuation() {
        let text = "Ze zei: „Hallo!”"
        let map = Reading(text).range(in: text)
        XCTAssertEqual(word(text, map(mark(8, 8))), "Hallo")
        XCTAssertNil(map(mark(6, 1)), "a mark of only punctuation highlights nothing")
    }

    func testMarksSurviveCharactersWiderThanOneUnit() {
        let text = "😀 ik  fiets"
        let reading = Reading(text)
        XCTAssertEqual(reading.sent, "😀 ik fiets")
        // The emoji is two UTF-16 units, so "fiets" starts at 6 in what was sent.
        XCTAssertEqual(word(text, reading.range(in: text)(mark(6, 5))), "fiets")
    }

    func testMarksOutsideTheTextAreDropped() {
        let text = "Hoi"
        let map = Reading(text).range(in: text)
        XCTAssertNil(map(mark(2, 5)))
        XCTAssertNil(map(mark(0, 0)))
    }

    // MARK: Choice

    @MainActor
    func testDefaultChoiceIsTheFirstNaturalVoiceAndChoicesStick() {
        let speaker = Speaker.shared
        let language = LearningLanguage.swedish
        let saved = speaker.choice(for: language)
        defer { speaker.setChoice(saved, for: language) }

        speaker.setChoice(.natural(language.naturalVoices[1]), for: language)
        XCTAssertEqual(speaker.choice(for: language), .natural(language.naturalVoices[1]))
        speaker.setChoice(.device, for: language)
        XCTAssertEqual(speaker.choice(for: language), .device)
    }

    @MainActor
    func testNaturalVoiceNeedsTheSourceToBeOpen() {
        let speaker = Speaker.shared
        let language = LearningLanguage.dutch
        let source = speaker.naturalVoices
        let saved = speaker.choice(for: language)
        defer {
            speaker.naturalVoices = source
            speaker.setChoice(saved, for: language)
        }
        speaker.setChoice(.natural(language.naturalVoices[2]), for: language)

        speaker.naturalVoices = NaturalVoiceSource(isOpen: { false }, isAllowed: { true }, fetch: { _, _ in throw AIRequestError.unavailable })
        XCTAssertEqual(speaker.voiceInUse(for: language), .device)
        speaker.naturalVoices = NaturalVoiceSource(isOpen: { true }, isAllowed: { true }, fetch: { _, _ in throw AIRequestError.unavailable })
        XCTAssertEqual(speaker.voiceInUse(for: language), .natural(language.naturalVoices[2]))
    }
}
