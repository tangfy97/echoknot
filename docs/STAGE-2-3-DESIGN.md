# Stage 2 + 3 design (data layer, sync, UI)

Working reference for the rewrite on `audit/ios-refactor`. Stage 0 and 1 are done (see
`AUDIT-2026-12-ios.md`). This file says what the new app is made of, so every piece lands in
the same shape.

## Goals

- Every knot and story is its own record, locally (SQLite) and in the cloud (Firestore). No
  more one-blob state, no 1 MiB ceiling, no whole-library overwrites.
- Sync never loses a local edit: records changed while a sync runs stay dirty and go up next
  time; a remote record replaces a local one only if it is newer.
- Native navigation, Dynamic Type everywhere, one accent colour, String Catalog strings.
- Capture is one step: type the word, save. AI fills the rest after saving.
- Echo opens with words already chosen; one tap writes the story.
- App Review blockers closed: AI consent before any AI call, subscription terms on the
  purchase screen, account deletion reachable whenever an account exists.

## Layers

```
App/            EchoknotApp, AppEnvironment (builds and injects everything)
Domain/         Knot, Echo, Preferences, LearningLanguage, ProficiencyLevel, WordGrammarInfo
Data/           Database (GRDB), LibraryStore, LegacyMigration, SyncEngine, FirestoreRemote,
                ExportService (JSON v3 + PDF), ImportService
Services/       EchoknotAPI (v1 client, from stage 1), AIModel, AccountModel,
                PremiumEntitlementService, FirebaseAuthService, AppStateCrypto (legacy read)
Legacy/         WordEntry, EchoStory, AppSettings, PersistedState, AppStorage: read-only,
                only for migrating 1.x data on device and in the old Firestore blob
Features/       Onboarding, Today, Wordbook, KnotDetail, Capture (KnotEditor), Echo,
                Settings, Paywall, Shared (theme, components)
Resources/      Localizable.xcstrings (en, zh-Hans, zh-Hant), Assets
```

`AppController` and `I18n.swift` go away.

## Domain

- `LearningLanguage`: BCP-47 raw values `nl es fr de ja ko it pt zh-Hans nb sv en`. Each has
  `apiName` ("Dutch", the name API v1 expects) and `init?(legacyName:)` for 1.x data.
- `Knot`: id, word, language, translation (may be empty until AI fills it), example,
  exampleTranslation, context (the anchor), tags, grammar, details (example clauses,
  etymology, synonyms), createdAt, updatedAt, deletedAt (tombstone).
- `Echo`: id, language, story, translation, knotIDs, words, isFavorite, createdAt, updatedAt,
  deletedAt.
- `Preferences`: learningLanguage, level, echoSentences (5–10), theme, aiConsent
  (granted/declined/undecided), onboardingCompleted, updatedAt. Synced as one record.
- The streak is computed from knot creation dates, not stored.

## Storage (GRDB)

`Application Support/echoknot/library.sqlite`, file protection
`completeUntilFirstUserAuthentication`. Tables `knot`, `echo`, `preferences` (one row),
`meta` (key/value: migration done, last pull time per collection, synced user id). Every
record row has `dirty` (needs push). `LibraryStore` (@Observable, @MainActor) keeps the live
arrays in memory and writes through to the database. Deleting sets `deletedAt` and `dirty`.

## Migration from 1.x

On first launch with an empty database, read the old encrypted `state.json` (AppStorage,
read-only), convert: language names to codes, `aiExpansion` into `grammar` + `details`,
ms timestamps to dates (updatedAt = createdAt), recent + favorite echoes into `Echo` rows,
settings into `Preferences` (onboarding and consent count as done for existing users who
already used AI). All migrated rows are dirty, so a signed-in Premium user uploads them.

## Sync (Firestore, Premium + Apple account only)

```
users/{uid}/knots/{id}     fields of Knot + updatedAt (client) + serverUpdatedAt (server time)
users/{uid}/echoes/{id}    same for Echo
users/{uid}/prefs/main     Preferences
users/{uid}/settings/profile   1.x blob: kept readable and writable for old app versions
```

One sync: pull (each collection, `serverUpdatedAt > lastPull - 60s`, from the server), then
push (dirty rows in batches of 400). Merge per record: apply remote unless the local row is
dirty and its `updatedAt` is newer. After a push, clear `dirty` only on rows whose
`updatedAt` did not change since they were read. First sync for an account whose new
collections are empty imports the 1.x blob first. Triggers: sign-in, app active, 3 s after
the last local change. Rules validate each record's fields and sizes.

Account deletion removes every document under `users/{uid}`, then the user.

## Import and export

Export JSON v3 (`echoknot.export.v3`: knots, echoes, preferences) and PDF. Import accepts
v3 and the 1.x v2 export; merges by id, newer `updatedAt` wins.

## UI

- Root: `TabView` (Today, Wordbook, Echo, Settings), each tab a `NavigationStack`. Capture is
  a sheet, opened from Today's primary button and the "+" in Wordbook's toolbar.
- Type: system text styles only (no fixed sizes, no in-app text size override). Knot words
  and large titles use the serif design.
- Colour: page background warm linen; one accent (clay, filled controls) that passes 4.5:1
  with its label; destructive red-clay; part-of-speech hues only for part of speech.
- Onboarding (first launch): learning language, then AI consent (what is sent, to whom,
  Allow / Not now), then Capture opens.
- Today: streak, today's knot, recent knots, Capture button. Empty state with Capture.
- Wordbook: `List` + `.searchable`, filter menu (language, part of speech), sort (newest,
  A–Z), swipe to delete with confirmation.
- Knot detail: word, translation, example (word highlighted), grammar, details, anchor,
  tags. Toolbar: Edit, Refill with AI, Delete.
- Capture / edit (`KnotEditor`): word first; Save creates the knot and AI fills empty
  fields afterwards (if consented and quota left); "Fill with AI" fills before saving.
- Echo: chosen words as removable chips (default: 5 most recent in the learning language),
  "Choose words" sheet (search, checkmarks, max 8, count), Generate pinned to the bottom,
  story card (highlighted words, translation toggle, favourite, share), history list.
- Settings (`Form`): Learning; AI (consent toggle, today's use); Premium (paywall or manage);
  Backup (Sign in with Apple, status, sync now, sign out); Data (export, import, reset);
  Account (delete); About (privacy, terms, support, version). App language follows iOS
  per-app language settings.
- Paywall: a custom StoreKit 2 sheet with restore, offer codes, privacy and terms links (see DESIGN.md).

## Not in scope

Spaced repetition (a product decision), web and mini program, retiring the 1.x API (after
the new version is adopted).
