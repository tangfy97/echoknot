# Echoknot iOS Beta Release Checklist

Last updated: February 19, 2026

## 1. Build and packaging

- [x] `xcodebuild` Debug build succeeds for `EchoknotIOS` on `generic/platform=iOS`.
- [x] `CFBundleShortVersionString` and `CFBundleVersion` are present in `Info.plist`.
- [x] App icon asset exists and compiles.
- [x] iPhone/iPad orientation support is explicitly declared.
- [ ] Set production signing team/profile in Xcode (`DEVELOPMENT_TEAM` is currently empty in `project.yml`).
- [ ] Archive and validate a Release build with signing enabled before upload.

## 2. Core app behavior

- [x] App launches without login and supports local-only usage.
- [x] Knots and settings persist across launches.
- [x] Export knots + favorite echos is available from Settings and generates structured JSON.
- [x] Settings includes a destructive "Start over" action to wipe local data and reset first-run state.
- [x] Language tags are shown for knots in lists/selectors.
- [x] Learning language options follow locale rules:
  - English UI hides `English`
  - Chinese UI (`zh-CN`, `zh-TW`) hides `Chinese`
  - `Chinese` label is explicit as Simplified (Mainland China)
- [x] Swedish is available as a learning language.
- [x] CEFR learning levels (`A2`, `B1-B2`, `C1`) are selectable in onboarding and settings.
- [x] AI auto-fill and Echo generation prompts are constrained by selected CEFR level.
- [x] App supports explicit Light/Dark mode with top-right sun/moon quick toggle.
- [x] Key page headers use consistent Scandinavian-style typography.
- [x] Knot connector symbol remains readable in dark mode.
- [x] Target-language knot words are orange while learner-translation words remain highly readable in both themes.
- [x] Sample sentence rendering is italic with knot-term highlight.
- [x] Quick select options are compact chips and capped to 5 selections for quick actions (includes "From today").

## 3. Data reliability (local-first)

- [x] Primary state file stored in Application Support (`state.json`).
- [x] Backup snapshot stored (`state.backup.json`).
- [x] UserDefaults fallback is maintained for recovery.
- [x] Saves are sequence-ordered to avoid stale writes overwriting fresh state.
- [x] Recovery path hydrates best available state source and heals primary storage.
- [x] Local snapshots are encrypted at rest (AES-GCM) with key material in iOS Keychain.

## 4. Privacy and network behavior

- [x] Settings includes clear local-first + privacy statement.
- [x] AI requests are only triggered by user action (auto-fill / expansion / echo generation).
- [x] AI endpoints are HTTPS (`api.groq.com` or Alibaba Cloud DashScope OpenAI-compatible endpoint).
- [x] Qwen routing is IP-gated to China (`CN`) and falls back to Groq outside China.
- [x] No account or cloud sync is required in this beta.
- [ ] Publish a hosted privacy policy URL in App Store Connect (use `PRIVACY_POLICY.md` as source text).

## 5. Documentation for review

- [x] `APP_REVIEW_NOTES.md` added.
- [x] `PRIVACY_POLICY.md` added.
- [x] Beta checklist added.
- [x] `TESTING.md` added with XCTest + coverage workflow.

## 6. Testing and quality gate

- [x] XCTest target (`EchoknotIOSTests`) configured in `project.yml`.
- [x] Unit test suite added for storage, controller, helpers, and smoke rendering.
- [x] `build-for-testing` passes for test target compilation.
- [x] Full `xcodebuild test` pass completed on iOS Simulator (`iPhone 17`, February 19, 2026).
- [x] Coverage gate met (`92.11%` app line coverage from latest local xcresult).

## 7. App Store Connect pre-submit actions

- [ ] Add app description, keywords, support URL, marketing URL.
- [ ] Add App Privacy questionnaire answers aligned with `PRIVACY_POLICY.md`.
- [ ] Add review notes from `APP_REVIEW_NOTES.md`.
- [ ] Upload required screenshots for iPhone and iPad.
- [ ] Add test instructions for TestFlight testers.
- [ ] Submit first beta build to TestFlight internal testing, then external testing if needed.
