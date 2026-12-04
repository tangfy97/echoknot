import Foundation

/// A natural voice: a person's voice in the learning language, read by Echoknot's server
/// (Azure AI Speech). Keep `id`s in step with VOICES in tang-spark.no netlify/echoknot/speech.mjs.
struct NaturalVoice: Identifiable, Hashable, Sendable {
    /// The Azure voice name, which the server accepts.
    let id: String
    /// The voice's first name, as the learner sees it.
    let name: String

    /// A short recording of `LearningLanguage.voicePreviewLine` in this voice, in the app.
    var previewURL: URL? { Bundle.main.url(forResource: id, withExtension: "mp3", subdirectory: "VoicePreviews") }
}

/// The voice that reads a learning language: one of its natural voices, or the device's own.
enum VoiceChoice: Hashable, Sendable {
    case natural(NaturalVoice)
    case device

    var naturalVoice: NaturalVoice? {
        if case let .natural(voice) = self { voice } else { nil }
    }
}

extension LearningLanguage {
    /// Three natural voices, the default first.
    var naturalVoices: [NaturalVoice] {
        let voices: [(String, String)] = switch self {
        case .dutch: [("nl-NL-FennaNeural", "Fenna"), ("nl-NL-MaartenNeural", "Maarten"), ("nl-NL-ColetteNeural", "Colette")]
        case .spanish: [("es-ES-ElviraNeural", "Elvira"), ("es-ES-AlvaroNeural", "Álvaro"), ("es-ES-IreneNeural", "Irene")]
        case .french: [("fr-FR-DeniseNeural", "Denise"), ("fr-FR-HenriNeural", "Henri"), ("fr-FR-EloiseNeural", "Eloïse")]
        case .german: [("de-DE-KatjaNeural", "Katja"), ("de-DE-ConradNeural", "Conrad"), ("de-DE-SeraphinaMultilingualNeural", "Seraphina")]
        case .japanese: [("ja-JP-NanamiNeural", "Nanami"), ("ja-JP-KeitaNeural", "Keita"), ("ja-JP-AoiNeural", "Aoi")]
        case .korean: [("ko-KR-SunHiNeural", "Sun-Hi"), ("ko-KR-InJoonNeural", "InJoon"), ("ko-KR-SeoHyeonNeural", "SeoHyeon")]
        case .italian: [("it-IT-ElsaNeural", "Elsa"), ("it-IT-DiegoNeural", "Diego"), ("it-IT-IsabellaNeural", "Isabella")]
        case .portuguese: [("pt-PT-RaquelNeural", "Raquel"), ("pt-PT-DuarteNeural", "Duarte"), ("pt-PT-FernandaNeural", "Fernanda")]
        case .chinese: [("zh-CN-XiaoxiaoNeural", "Xiaoxiao"), ("zh-CN-YunxiNeural", "Yunxi"), ("zh-CN-XiaohanNeural", "Xiaohan")]
        case .norwegian: [("nb-NO-PernilleNeural", "Pernille"), ("nb-NO-FinnNeural", "Finn"), ("nb-NO-IselinNeural", "Iselin")]
        case .swedish: [("sv-SE-SofieNeural", "Sofie"), ("sv-SE-MattiasNeural", "Mattias"), ("sv-SE-HilleviNeural", "Hillevi")]
        case .english: [("en-US-AvaNeural", "Ava"), ("en-US-AndrewNeural", "Andrew"), ("en-US-EmmaNeural", "Emma")]
        }
        return voices.map { NaturalVoice(id: $0.0, name: $0.1) }
    }

    /// What every voice says when tried: the same everyday line, so voices compare fairly.
    /// The natural voices' recordings of it ship in Resources/VoicePreviews.
    var voicePreviewLine: String {
        switch self {
        case .dutch: "Hoi! Zullen we straks een kopje koffie drinken op de markt?"
        case .spanish: "¡Hola! ¿Tomamos un café en el mercado más tarde?"
        case .french: "Salut ! On prend un café au marché tout à l'heure ?"
        case .german: "Hallo! Wollen wir später auf dem Markt einen Kaffee trinken?"
        case .japanese: "こんにちは！あとで市場でコーヒーを飲みませんか？"
        case .korean: "안녕하세요! 이따가 시장에서 커피 한잔할까요?"
        case .italian: "Ciao! Più tardi prendiamo un caffè al mercato?"
        case .portuguese: "Olá! Vamos tomar um café no mercado mais logo?"
        case .chinese: "你好！等会儿一起去市场喝杯咖啡吧？"
        case .norwegian: "Hei! Skal vi ta en kopp kaffe på torget senere?"
        case .swedish: "Hej! Ska vi ta en kopp kaffe på torget senare?"
        case .english: "Hi! Shall we grab a coffee at the market later?"
        }
    }
}
