import XCTest
@testable import Echoknot

final class StartupPerformanceTests: XCTestCase {
    func testWarmStartStateDecodePerformance() throws {
        let defaults = isolatedUserDefaults()
        let entries = (0..<200).map { index in
            TestFixtures.word(
                id: "id-\(index)",
                word: "word-\(index)",
                translation: "translation-\(index)",
                sample: "Sample \(index)",
                sampleTranslation: "Sample translation \(index)",
                context: "Context \(index)",
                language: index % 2 == 0 ? "Dutch" : "Norwegian",
                createdAt: Int64(index)
            )
        }

        let state = PersistedState(vocab: entries, settings: .default)
        let data = try JSONEncoder().encode(state)
        defaults.set(data, forKey: AppStorage.defaultsKey)

        measure(metrics: [XCTClockMetric()]) {
            _ = AppStorage.warmStartState(userDefaults: defaults)
        }
    }
}
