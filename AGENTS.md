# Echoknot: handoff for coding agents

Read this first, then [docs/DESIGN.md](docs/DESIGN.md) and [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md).
The owner works in Chinese and English; code and docs are in English.

## Rules

1. `ios/Echoknot/project.yml` is the source of truth for the Xcode project. Edit it, then
   `xcodegen generate`. Never hand-edit the `.xcodeproj`.
2. All custom styling lives in `Features/Shared/Theme.swift` (palette, type and the knot mark in
   `Shared/Palette.swift`, which the widgets share) and follows docs/DESIGN.md
   (the TangSpark language shared with MaskCopy). Standard system controls otherwise.
3. Make the UI self-explanatory: short labels, no explanation paragraphs.
4. No AI request leaves the device unless `Preferences.aiConsent == .granted`.
5. Prompts belong on the server (tang-spark.no `netlify/echoknot/prompts.mjs`), never in the app.
6. If something changes what leaves the device, update [PRIVACY.md](PRIVACY.md), the website's
   privacy section and `PrivacyInfo.xcprivacy` in the same change.
7. Strings are English in code; translations live in `Resources/Localizable.xcstrings`
   (zh-Hans, zh-Hant). Use the app's terms: 词结 / 詞結, 词结书, 回声, 记录.
8. `web/`, `miniapp/` and `packages/` are not maintained; leave them alone.

## Map (`ios/Echoknot/`)

```
App/        EchoknotApp (Firebase + App Check setup), AppEnvironment, RootView (tabs)
Domain/     Knot, Echo, Preferences, LearningLanguage (BCP-47), grammar types, AI limits; WordForms
            (a word's forms in text), StoryWords (Echo's offer), TieGame (Match words),
            PhotoText (a photo's words, their places and sentences)
Data/       LibraryDatabase (GRDB/SQLite), LibraryStore (live arrays, write-through),
            SyncEngine + FirestoreRemote (per-record sync), LegacyMigration, LibraryTransfer
Services/   EchoknotAPI (API v1 client), AIModel, AccountModel, FirebaseAuthService,
            PremiumEntitlementService, Speaker (natural voices from the server for Premium,
            else the device's voices), WordbookPlayer (reads the wordbook in order),
            PhotoReader (text in a photo)
Features/   Today, Photo, Wordbook, Knot (detail, editor), Echo, Settings, Premium (paywall), Onboarding, Shared
Shared/     In the app and the widgets: Palette (colors, fonts, knot mark), WidgetSnapshot (the
            day's picks, the file in the App Group)
Shared/     (also) ShareInbox, Highlight (word marks), FlowLayout
Widget/     EchoknotWidgets: the day's word (small, Lock Screen), its example and the saying
            (medium, large); tap opens the knot
Share/      EchoknotShare: text shared from any app becomes a knot (tap the word in the sentence)
Legacy/     1.x models and storage, read only, for migration. Remove once 1.x is gone.
Tests/      Unit and view smoke tests; FakeRemote stands in for Firestore
```

## How it works

- **Library**: `LibraryStore` holds knots, echoes and preferences in memory and writes every change
  to SQLite at once, with `updatedAt` (whole milliseconds) and a `dirty` flag. Deletions are
  tombstones.
- **Sync** (Premium + Apple account): pull each collection since the last server time (60 s
  overlap), merge newer-wins per record, push dirty rows, clear `dirty` only where `updatedAt` is
  unchanged. Retries back off 10 s → 10 min. A 1.x backup written by an old app version is merged
  whenever its timestamp moves.
- **AI**: every device signs in to Firebase anonymously; `EchoknotAPIClient` sends the ID token,
  App Check token, StoreKit JWS and time zone. The server owns limits; the app shows its numbers.
- **Listening**: with Premium and AI allowed, `Speaker` asks `POST /speak` for MP3 plus word timings
  (Azure, cached on the server and in Caches/NaturalVoices) and maps them back to the text for
  marking; otherwise, or on any failure, `AVSpeechSynthesizer`. Voice ids in `Domain/Voices.swift`
  match `VOICES` in tang-spark.no `netlify/echoknot/speech.mjs`.
- **Premium**: one subscription group, yearly (free trial) and monthly; ids in `PremiumProducts`.
  Every gate goes through `AccountModel.allows(_:)`; any screen opens the one paywall with
  `@Environment(\.showPaywall)`, naming the feature that led there; a sheet whose content can ask
  carries `.hostsRequests()`. Plan: docs/PREMIUM.md.
- **Widgets**: the app writes `widget-snapshot.json` (words with a meaning, the language's
  sayings) to App Group `group.com.tangspark.echoknot` at launch and whenever it goes to the
  background, and reloads the widget only if it changed. The widget picks the day's word and saying
  with `DailyPick`, as Today does, with entries for the next three midnights.
  `echoknot://knot/<id>` opens a knot.
- **Capture control** (iOS 18): `CaptureControl` in the widget extension runs `Shared/CaptureIntent.swift`
  (`openAppWhenRun`), which opens Today with the cursor in its field; from Control Center, the
  Lock Screen or the Action button. Not built into the share extension.
- **iPhone search and Siri**: whenever the widget snapshot changes, its words replace the app's
  Spotlight domain (`Data/SpotlightIndex.swift`); a result opens the knot. `App/Intents.swift`:
  "Add a word" (Siri, Shortcuts, Spotlight, Action button) drops the word into the share inbox;
  "Knot of the day" answers from the snapshot. Both stay on the device.
- **Share extension**: it can't open the library, so it appends `{word, context}` to
  `share-inbox.json` in the App Group. The app takes the inbox at launch and on every return,
  adds new words in the learning language and fills them with AI; a word already saved only gains
  the sentence as where it was met. Only the word goes to AI, as with any capture.
- **Words from a photo**: `PhotoReader` runs Vision's recognizer on the device (older systems don't
  know Dutch, Norwegian or Swedish; it then reads them as other Latin text, uncorrected).
  `PhotoText` joins lines into sentences, cuts them into words with their places and finds the ones
  already saved. The photo is neither stored nor sent; a word added goes to AI like any capture.
- **Migration**: on first launch, 1.x `state.json` is converted into records; the 1.x files are
  erased once every knot is confirmed in SQLite.

## Build, test, debug

```sh
scripts/check.sh
```

- Debug builds use App Check's debug provider; register its token in the Firebase console before
  the server enforces App Check.
- `ECHOKNOT_DEBUG_SYNC_ANONYMOUS=1` (Debug only) syncs the anonymous account, to test sync and rules
  without Premium: `SIMCTL_CHILD_ECHOKNOT_DEBUG_SYNC_ANONYMOUS=1 xcrun simctl launch booted com.tangspark.echoknot.ios`.
- `ECHOKNOT_DEBUG_PREMIUM=1` (Debug only) opens Premium screens without a purchase; the server still
  decides its own limits. `ECHOKNOT_API_BASE_URL` points the app at another API v1, such as a local
  one.
- Unsigned simulator builds can't use the keychain, so Firebase sign-in fails there; for manual
  testing build with ad-hoc signing (`CODE_SIGN_IDENTITY=-`), as Xcode's Run does.
- Unit tests run inside the app; the host shows nothing and touches no live service.
