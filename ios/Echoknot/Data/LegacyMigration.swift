import Foundation

/// Converts 1.x data (one `PersistedState` blob) into records. Used once on device and once
/// per account for the old Firestore backup.
enum LegacyConverter {
    struct Result {
        var knots: [Knot]
        var echoes: [Echo]
        var preferences: Preferences
    }

    static func convert(_ state: PersistedState, now: Date = .now) -> Result {
        let settings = state.settings
        let learningLanguage = LearningLanguage(legacyName: settings.targetLanguage) ?? .dutch

        let knots = state.vocab.map { entry -> Knot in
            let created = Date(millis: entry.createdAt)
            let translation = entry.translation.trimmingCharacters(in: .whitespacesAndNewlines)
            let expansion = entry.aiExpansion
            let details = KnotDetails(
                exampleClauses: expansion?.exampleClauses ?? [],
                etymology: expansion?.etymology?.nilIfEmpty,
                synonyms: expansion?.synonyms ?? []
            )
            return Knot(
                id: entry.id,
                word: entry.word,
                language: LearningLanguage(legacyName: entry.language) ?? learningLanguage,
                translation: translation == "..." ? "" : translation,
                example: entry.sampleUsage?.nilIfEmpty ?? expansion?.exampleSentence.nilIfEmpty,
                exampleTranslation: entry.sampleUsageTranslation?.nilIfEmpty,
                context: entry.context?.nilIfEmpty,
                tags: entry.tags,
                grammar: entry.effectiveGrammar,
                details: details.isEmpty ? nil : details,
                createdAt: created,
                updatedAt: created
            )
        }

        let favoriteIDs = Set(state.favoriteEchos.map(\.id))
        var seen = Set<String>()
        let echoes = (state.favoriteEchos + state.recentEchos).compactMap { story -> Echo? in
            guard seen.insert(story.id).inserted else { return nil }
            let created = Date(millis: story.createdAt)
            return Echo(
                id: story.id,
                language: LearningLanguage(legacyName: story.language) ?? learningLanguage,
                story: story.sourceStory,
                translation: story.englishStory,
                knotIDs: story.selectedWordIDs,
                words: story.selectedWords,
                isFavorite: favoriteIDs.contains(story.id),
                createdAt: created,
                updatedAt: created
            )
        }

        var preferences = Preferences()
        preferences.learningLanguage = learningLanguage
        preferences.level = settings.proficiencyLevel
        preferences.echoSentences = min(max(settings.echoSentenceLimit, Preferences.echoSentenceRange.lowerBound), Preferences.echoSentenceRange.upperBound)
        preferences.theme = settings.themeMode
        preferences.onboardingCompleted = settings.onboardingSeen
        // 1.x never asked. Existing users are asked once before the next AI call.
        preferences.aiConsent = .undecided
        preferences.updatedAt = settings.lastMutationAtMs > 0 ? Date(millis: settings.lastMutationAtMs) : now.truncatedToMillis

        return Result(knots: knots, echoes: echoes, preferences: preferences)
    }

    /// Whether a 1.x state holds anything worth bringing over.
    static func hasContent(_ state: PersistedState) -> Bool {
        !state.vocab.isEmpty || !state.recentEchos.isEmpty || !state.favoriteEchos.isEmpty || state.settings.onboardingSeen
    }
}

/// Moves the 1.x on-device library into SQLite the first time the new app runs.
enum LegacyMigration {
    static let doneKey = "legacyMigrationDone"

    @MainActor
    static func runIfNeeded(store: LibraryStore, legacy: AppStorage = .shared) async {
        guard (try? store.database.meta(doneKey)) == nil else { return }
        let state = await legacy.loadAppState()
        if LegacyConverter.hasContent(state) {
            let converted = LegacyConverter.convert(state)
            store.merge(knots: converted.knots, echoes: converted.echoes, preferences: converted.preferences, markDirty: true)
            // Erase the 1.x files only once every knot is really in SQLite; otherwise try again next launch.
            let stored = Set(((try? store.database.load())?.knots ?? []).map(\.id))
            guard converted.knots.allSatisfy({ stored.contains($0.id) }) else { return }
        }
        guard (try? store.database.setMeta(doneKey, "1")) != nil else { return }
        await legacy.eraseLegacyData()
    }
}
