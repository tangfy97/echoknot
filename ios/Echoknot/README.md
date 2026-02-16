# Echoknot iOS (SwiftUI)

This folder contains the native iOS app for Echoknot.

## Current architecture

- App state controller: `Controllers/AppController.swift`
- Local persistence: `Services/AppStorage.swift`
- UI: SwiftUI screens under `Views/`
- Localization: `Helpers/I18n.swift` (`en`, `zh-CN`, `zh-TW`)

### Local-first storage reliability

`AppStorage` uses a layered strategy:

1. Primary snapshot file: `Application Support/echoknot/state.json`
2. Recovery backup file: `Application Support/echoknot/state.backup.json`
3. UserDefaults fallback (`echoknot_state_v2`, legacy key `echoknot_state`)

Writes are sequence-ordered (`sequence` guard) so stale async saves cannot overwrite newer snapshots.

### Startup and responsiveness notes

Recent performance updates:

- Warm-start from `UserDefaults` to avoid blank startup while full hydration runs.
- First-load hydration starts from `RootContainerView.task`, not app init, to prioritize first frame.
- Dashboard grouping is cached in state and recomputed only when `vocab` or group mode changes.
- Echo selection/list metadata is cached and recomputed only when `vocab` changes.
- Date/time formatters and language labels are cached to avoid per-row object churn.
- Selection and draft rules are extracted into testable engines:
  - `Helpers/EchoSelectionEngine.swift`
  - `Helpers/AddWordDraftEngine.swift`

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

Latest local XCTest run (February 16, 2026): `51` tests passing, app coverage `92.11%`.

## Beta release docs

- `BETA_RELEASE_CHECKLIST.md`
- `APP_REVIEW_NOTES.md`
- `PRIVACY_POLICY.md`
- `APP_STORE_CONNECT_SUBMISSION_TEMPLATE.md`
- `TESTING.md`
