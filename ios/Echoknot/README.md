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
- Root layout uses safe-area aware bottom inset navigation for Dynamic Island / gesture-bar friendly spacing.
- Selection and draft rules are extracted into testable engines:
  - `Helpers/EchoSelectionEngine.swift`
  - `Helpers/AddWordDraftEngine.swift`

### Recent feature updates (February 19, 2026)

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

### Free-plan AI limits (current behavior)

- Daily limits are enforced in `Models/AppSettings.swift`:
  - `dailyAutoFillLimit = 30`
  - `dailyEchoLimit = 10`
- Daily counters are persisted in settings state:
  - `dailyAutoFillCount`
  - `dailyEchoCount`
  - `dailyAICallDate` (`yyyy-MM-dd`, local timezone)
- Counter rollover logic runs in `AppController.resetDailyAIQuotaIfNeeded()` and resets usage at local midnight.
- Credits are consumed only after successful actions:
  - Auto-fill success in `Views/Screens/AddWordView.swift` triggers `consumeAutoFillCredit()`
  - Echo generation success in `Views/Screens/EchoView.swift` triggers `consumeEchoCredit()`
- Echo generation input limits remain:
  - At least 3 selected knots
  - At most 8 selected knots per generation (`prefix(8)`)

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

Latest local XCTest run (February 19, 2026): `70` tests passing.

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

## AI provider setup (Groq and Qwen)

1. Copy `Config/LocalSecrets.example.xcconfig` to `Config/LocalSecrets.xcconfig`.
2. Fill credentials in `LocalSecrets.xcconfig` (it is gitignored).

Premium sync setup:

```xcconfig
PREMIUM_SUBSCRIPTION_PRODUCT_ID = <your-app-store-subscription-product-id>
```

If this key is blank, the app hides purchasing behind an "unconfigured" message and keeps the feature local-only.

Groq (default):

```xcconfig
AI_PROVIDER = groq
GROQ_API_KEY = <your-groq-key>
GROQ_MODEL = llama-3.1-8b-instant
```

Alibaba Cloud Qwen (single-provider setup, works with regional endpoints such as Beijing or Frankfurt):

```xcconfig
AI_PROVIDER = qwen
QWEN_API_KEY = <your-dashscope-key>
QWEN_MODEL = qwen3.5-plus
QWEN_BASE_URL = https://<WorkspaceId>.eu-central-1.maas.aliyuncs.com/compatible-mode/v1
```

For mainland-only deployment, use:

```xcconfig
QWEN_BASE_URL = https://dashscope.aliyuncs.com/compatible-mode/v1
```

Optional: set `QWEN_CHAT_COMPLETIONS_URL` to override the full endpoint directly.

Provider selection rule:
- If `AI_PROVIDER = qwen`, the app uses Qwen for all users.
- If `AI_PROVIDER = groq`, the app uses Groq as primary.
- If `AI_PROVIDER = auto`, the app prefers Qwen when only Qwen credentials are configured; otherwise it keeps Groq as primary.
- For testing only, you can still set `AI_IP_COUNTRY_CODE_OVERRIDE = CN` (or `US`).

Runtime fallback rule (outside China):
- Primary provider is Groq.
- If Groq returns quota/no-response style failures (for example `429` / exhausted credits), the app retries once against Qwen using the Singapore DashScope endpoint:
  - `https://dashscope-intl.aliyuncs.com/compatible-mode/v1/chat/completions`
- The same `QWEN_API_KEY` is used for this fallback path.
