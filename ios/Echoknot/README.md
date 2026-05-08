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

### AI usage limits (current behavior)

- Daily limits are enforced in `Models/AppSettings.swift`:
  - `freeDailyAutoFillLimit = 30`
  - `premiumDailyAutoFillLimit = 200`
  - `freeDailyEchoLimit = 10`
  - `premiumDailyEchoLimit = 30`
- Daily counters are persisted in settings state:
  - `dailyAutoFillCount`
  - `dailyEchoCount`
  - `dailyAICallDate` (`yyyy-MM-dd`, local timezone)
- Counter rollover logic runs in `AppController.refreshDailyAIQuotaIfNeeded()` and resets usage at local midnight.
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

## AI setup

1. Copy `Config/LocalSecrets.example.xcconfig` to `Config/LocalSecrets.xcconfig`.
2. Set the production AI backend URL in `LocalSecrets.xcconfig`.

Production builds must use a backend proxy. Provider API keys are intentionally not mapped into the iOS app `Info.plist`.

```xcconfig
AI_PROXY_URL = https://<your-backend>/api/ai/chat
```

The backend endpoint accepts:

```json
{"prompt":"...","jsonMode":true,"temperature":0.4}
```

and returns an OpenAI-compatible chat completion response. The backend should keep model-provider keys in server environment variables and enforce abuse controls such as App Check, rate limits, request size limits, and provider quota alarms.

Premium sync setup:

```xcconfig
PREMIUM_SUBSCRIPTION_PRODUCT_ID = <your-app-store-subscription-product-id>
```

If this key is blank, the app hides purchasing behind an "unconfigured" message and keeps the feature local-only.

Direct Qwen credentials are supported only through process environment for local XCTest/development. Do not ship app builds with provider keys in the bundle.

Alibaba Cloud Qwen local test example:

```xcconfig
AI_PROVIDER = qwen
QWEN_API_KEY = <your-dashscope-key>
QWEN_MODEL = qwen3.5-plus
QWEN_CHAT_COMPLETIONS_URL = https://ws-55tuc4alo2zjtslm.eu-central-1.maas.aliyuncs.com/compatible-mode/v1/chat/completions
```

For mainland-only deployment, use:

```xcconfig
QWEN_BASE_URL = https://dashscope.aliyuncs.com/compatible-mode/v1
```

Optional: set `QWEN_CHAT_COMPLETIONS_URL` to override the full endpoint directly.
