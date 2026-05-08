# iOS Testing Guide

Last updated: May 8, 2026

## Goals

- Keep local storage and app-state behavior reliable.
- Prevent launch/performance regressions in state-heavy paths.
- Keep app-wide line coverage at or above 90% for beta readiness.

## XCTest scope

Current test suite is in `ios/Echoknot/Tests`:

- `AppStorageTests.swift`
  - round-trip save/load
  - sequence ordering safety
  - backup fallback
  - defaults fallback
  - warm-start state loading
  - target-language normalization
- `AppControllerTests.swift`
  - hydration/start behavior
  - warm-start behavior
  - mutation-before-hydration safety
  - persistence calls for settings/delete/quota/walkthrough
  - add-word async expansion updates
  - export snapshot structure (JSON)
  - export PDF file generation
- `I18nAndUIHelpersTests.swift`
  - localization fallback/interpolation
  - text utilities and parsing helpers
- `AIServiceTests.swift`
  - Qwen/proxy response parsing
  - quota/network error normalization
  - request auth wiring
- `EchoSelectionEngineTests.swift`
  - language-safe selection rules
  - anchor aggregation
- `AddWordDraftEngineTests.swift`
  - capture rules
  - hint merge rules
  - draft construction
- `StartupPerformanceTests.swift`
  - warm-start decode performance benchmark
- `ViewSmokeTests.swift`
  - render smoke coverage for all major screens/components
  - walkthrough and multi-screen root-container paths
  - knot detail AI/fallback branches
  - Wordbook large-library rendering with scaled navigation/filter controls
  - Settings Premium card and floating bottom navigation rendering

## Generate project

```sh
xcodegen generate --spec ios/Echoknot/project.yml
```

## Build tests (compile validation)

```sh
xcodebuild -project ios/Echoknot/EchoknotIOS.xcodeproj \
  -scheme EchoknotIOS \
  -configuration Debug \
  -destination 'id=00006030-001678342128001C' \
  -derivedDataPath /tmp/echoknot-tests-mac \
  CODE_SIGNING_ALLOWED=NO build-for-testing
```

Notes:
- The command above validates that all XCTest sources compile.
- In CI environments without Simulator runtime or signing, this is the most reliable gate.

## Run tests

Preferred (iOS Simulator with runtime installed):

```sh
xcodebuild -project ios/Echoknot/EchoknotIOS.xcodeproj \
  -scheme EchoknotIOS \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -derivedDataPath /tmp/echoknot-tests \
  test
```

Alternative (Designed-for-iPad/iPhone on Mac) requires valid development signing.

## Coverage

After a successful `xcodebuild test`, get summary coverage:

```sh
xcrun xccov view --report /path/to/Test-*.xcresult
```

Optional machine-readable coverage report:

```sh
xcrun xccov view --report --json /path/to/Test-*.xcresult
```

Most recent local verification (May 8, 2026):

- `xcodebuild test -only-testing:EchoknotIOSTests/ViewSmokeTests` passed (`14` tests, `0` failures) on `iPhone 17` simulator.
- This smoke run covered the latest Settings Premium card, large-library Wordbook, and floating navigation changes.
- Run the full suite before App Store upload after subscription sandbox credentials and Firebase production rules are finalized.

## Known environment blockers

In restricted environments, two blockers are common:

1. No available Simulator runtimes (`CoreSimulator` unavailable)
2. Unsigned iOS app cannot be installed for test execution on Mac destination

When these happen, use `build-for-testing` as compile gate and run full `test` on a signed machine/CI runner with Simulator runtime.
