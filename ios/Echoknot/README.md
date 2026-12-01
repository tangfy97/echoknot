# Echoknot iOS (SwiftUI)

This folder contains the native iOS app for Echoknot.

## Current architecture

- App state controller: `Controllers/AppController.swift`
- Local persistence: `Services/AppStorage.swift`
- Premium entitlement: `Services/PremiumEntitlementService.swift` (StoreKit 2)
- Optional cloud backup/sync: `Services/FirebaseAuthService.swift` + `Services/FirestoreSyncService.swift`
- UI: SwiftUI screens under `Views/`
- Localization: `Helpers/I18n.swift` (`en`, `zh-CN`, `zh-TW`)

## Free vs Premium

- Free tier:
  - No login required
  - Fully usable with local-only storage
  - Export remains available from Settings
- Premium tier:
  - Unlocks optional cloud backup/sync
  - Raises daily AI quota for heavy vocabulary capture/review
  - Requires Apple subscription entitlement before account sign-in is shown
  - Uses `Sign in with Apple` for account access
- Voucher / temporary access:
  - Handled through App Store subscription Offer Codes
  - Redemptions unlock the same Premium entitlement for the offer duration

### Local-first storage reliability

`AppStorage` uses a layered strategy:

1. Primary snapshot file: `Application Support/echoknot/state.json`
2. Recovery backup file: `Application Support/echoknot/state.backup.json`
3. UserDefaults fallback (`echoknot_state_v2`, legacy key `echoknot_state`)

Stored snapshots are encrypted at rest using `AES.GCM.256` before being written to disk/defaults. The symmetric key is kept in iOS Keychain (`AfterFirstUnlockThisDeviceOnly`). Existing plaintext snapshots are still readable and auto-migrate on next save.

Crypto is separated behind `AppStateCryptor` / `AppStateKeyProvider` to support future cloud key management.

Writes are sequence-ordered (`sequence` guard) so stale async saves cannot overwrite newer snapshots.

### Startup and responsiveness notes

Recent performance updates:

- Warm-start from `UserDefaults` to avoid blank startup while full hydration runs.
- First-load hydration starts from `RootContainerView.task`, not app init, to prioritize first frame.
- Dashboard grouping is cached in state and recomputed only when `vocab` or group mode changes.
- Echo selection/list metadata is cached and recomputed only when `vocab` changes.
- Date/time formatters and language labels are cached to avoid per-row object churn.
- Root layout uses a floating Liquid Glass-style navigation island with content padding for Dynamic Island / gesture-bar friendly spacing.
- Selection and draft rules are extracted into testable engines:
  - `Helpers/EchoSelectionEngine.swift`
  - `Helpers/AddWordDraftEngine.swift`

### Recent feature updates (May 8, 2026)

- Wordbook now scales to large libraries:
  - Explore, Search, and All modes separate discovery from direct lookup.
  - Date filters include Today, Recent 3 days, Recent week, and Recent month.
  - Part-of-speech, first-letter, and alphabet jump controls reduce endless scrolling for hundreds or thousands of knots.
  - View smoke tests include a large-library Wordbook scenario.
- Settings Premium card now presents the full Premium value:
  - Optional cloud backup/sync.
  - Higher daily AI quota for adding words and generating Echo stories.
  - Sign in with Apple appears only after Premium entitlement is active.
- Bottom navigation uses a floating Liquid Glass-style island:
  - iOS 26+ uses native interactive glass effects.
  - Older iOS versions use a translucent material fallback.
  - Main content pads around the floating island so it does not cover lower page controls.
- Main navigation icons were audited to avoid generic AI-style symbols:
  - Echo uses a quote-bubble metaphor.
  - Wordbook, Add, and Settings use direct task metaphors.

### Earlier feature updates

- CEFR level controls for AI content:
  - Beginner (`A2`)
  - Intermediate (`B1-B2`)
  - Advanced (`C1`)
  - Level is configurable in Settings and onboarding, and is applied to AI auto-fill sentence complexity and Echo story complexity.
- Learning language rules by UI locale:
  - English UI: learning option `English` is hidden.
  - Chinese UI (`zh-CN`, `zh-TW`): learning option `Chinese` is hidden.
  - Chinese learning label is explicit: `Chinese (Simplified, Mainland China)`.
- Added `Swedish` as a learning language option.
- Added app appearance mode toggle:
  - Explicit `Light` / `Dark` mode (persisted in settings state).
  - Global top-right quick toggle button with sun/moon icon.
- Updated visual system for readability:
  - Dynamic light/dark palette for text, surfaces, borders, and glass effects.
  - Dark-mode-aware knot connector symbol styling.
  - Consistent Scandinavian-style page headers across key screens.

### AI usage limits

- The server enforces daily limits per user and per local day (tang-spark.no
  `netlify/echoknot/quota.mjs`): free 30 auto-fills and 10 Echo stories, Premium 200 and 30.
- A credit is spent only when the AI call succeeds; failed calls are refunded.
- The app shows the server's numbers (`AppController.aiQuota`) and refreshes them on launch,
  on returning to the foreground and at midnight. The constants in `Models/AppSettings.swift`
  are only for the Premium card and must match the server.
- Echo uses 3 to 8 knots per story.

## Build

Generate project:

```sh
xcodegen generate --spec ios/Echoknot/project.yml
```

Build (unsigned debug):

```sh
xcodebuild -project ios/Echoknot/EchoknotIOS.xcodeproj \
  -scheme EchoknotIOS \
  -configuration Debug \
  -destination generic/platform=iOS \
  -derivedDataPath /tmp/echoknot-derived \
  CODE_SIGNING_ALLOWED=NO build
```

## Testing

See `TESTING.md` for full test strategy, commands, and coverage workflow.

Latest local XCTest smoke run (May 8, 2026): `ViewSmokeTests` passed on `iPhone 17` simulator.

## Beta release docs

- `BETA_RELEASE_CHECKLIST.md`
- `APP_REVIEW_NOTES.md`
- `PRIVACY_POLICY.md`
- `APP_STORE_CONNECT_SUBMISSION_TEMPLATE.md`
- `TESTING.md`

## Export formats

- Settings supports local export as:
  - JSON (`structured, machine-readable`)
  - PDF (`simple, human-readable summary`)
- Dashboard "All knots" card includes the iOS share/export icon with the same JSON/PDF export options.

## AI setup

The app never builds prompts or holds provider keys. It calls the Echoknot API v1
(`https://tang-spark.no/echoknot/api/v1`, source in the tang-spark.no repo under
`netlify/echoknot/`):

- `POST /enrich` `{ word, language, learnerLocale, level }`
- `POST /echo` `{ words[3-8], language, learnerLocale, level, sentences }`
- `GET /quota`

Each request carries a Firebase ID token (every device signs in anonymously; Sign in with
Apple links onto that user), an App Check token when available, the StoreKit 2 signed
transaction for Premium, and the device time zone. The server owns prompts, daily limits
and Premium checks. `Services/EchoknotAPI.swift` is the client. Set `ECHOKNOT_API_BASE_URL`
in the scheme environment to point a debug build at another server.

Premium sync setup:

```xcconfig
PREMIUM_SUBSCRIPTION_PRODUCT_ID = com.tangspark.echoknot.premium.monthly
```

If this key is blank, the app hides purchasing behind an "unconfigured" message and keeps the feature local-only.
