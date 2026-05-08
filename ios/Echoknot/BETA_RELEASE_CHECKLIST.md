# Echoknot iOS Beta Release Checklist

Last updated: May 8, 2026

## 1. Build and packaging

- [x] `xcodebuild` Debug build succeeds for `EchoknotIOS` on `generic/platform=iOS`.
- [x] `CFBundleShortVersionString` and `CFBundleVersion` are present in `Info.plist`.
- [x] App icon asset exists and compiles.
- [x] iPhone/iPad orientation support is explicitly declared.
- [x] Firebase config file is bundled with the app target.
- [x] Sign in with Apple entitlement file is included in the app target.
- [x] Set production signing team/profile in Xcode (`DEVELOPMENT_TEAM = X933P26489` in `project.yml`).
- [x] Set `PREMIUM_SUBSCRIPTION_PRODUCT_ID` in `LocalSecrets.xcconfig` or release xcconfig (`com.tangspark.echoknot.premium.monthly`).
- [ ] Archive and validate a Release build with signing enabled before upload.

## 2. Core app behavior

- [x] App launches without login and supports local-only usage.
- [x] Knots and settings persist across launches.
- [x] Export knots + favorite echos is available from Settings and generates structured JSON/PDF.
- [x] Settings includes a destructive "Start over" action to wipe local data and reset first-run state.
- [x] Free tier messaging clearly states the app remains local-only without Premium.
- [x] Premium users are prompted to sign in with Apple only after entitlement is active.
- [x] Cloud backup controls are not shown as an always-on requirement for basic usage.
- [x] Language tags are shown for knots in lists/selectors.
- [x] Learning language options follow locale rules:
  - English UI hides `English`
  - Chinese UI (`zh-CN`, `zh-TW`) hides `Chinese`
  - `Chinese` label is explicit as Simplified (Mainland China)
- [x] Swedish is available as a learning language.
- [x] CEFR learning levels (`A2`, `B1-B2`, `C1`) are selectable in onboarding and settings.
- [x] AI auto-fill and Echo generation prompts are constrained by selected CEFR level.
- [x] App supports explicit Light/Dark mode with top-right sun/moon quick toggle.
- [x] Wordbook supports large libraries with Explore/Search/All modes, date filters, part-of-speech filters, first-letter filters, and alphabet jump.
- [x] Settings Premium card explains both optional cloud backup/sync and higher AI quota.
- [x] Floating Liquid Glass-style bottom navigation avoids blocking lower-page content.

## 3. Data reliability (local-first)

- [x] Primary state file stored in Application Support (`state.json`).
- [x] Backup snapshot stored (`state.backup.json`).
- [x] UserDefaults fallback is maintained for recovery.
- [x] Saves are sequence-ordered to avoid stale writes overwriting fresh state.
- [x] Recovery path hydrates best available state source and heals primary storage.
- [x] Local snapshots are encrypted at rest (AES-GCM) with key material in iOS Keychain.
- [x] Losing Premium entitlement keeps the app usable in local-only mode.

## 4. Privacy, accounts, and network behavior

- [x] Settings includes clear local-first + privacy messaging.
- [x] No account is required for free/local-only usage.
- [x] Sign in with Apple is only presented for Premium backup/sync.
- [x] Cloud backup is optional and only runs after entitlement plus sign-in.
- [x] AI requests are only triggered by user action (auto-fill / expansion / echo generation).
- [x] AI endpoints are HTTPS (Echoknot backend proxy and Alibaba Cloud DashScope/Qwen upstream).
- [x] Production AI proxy URL is configured as `https://tang-spark.no/echoknot/api/ai/chat`; provider keys are not bundled in the iOS app.
- [ ] Firebase Authentication Apple provider is enabled in the production Firebase project.
- [ ] Cloud Firestore is created and security rules are published in the production Firebase project.
- [ ] Publish a hosted privacy policy URL in App Store Connect (use `PRIVACY_POLICY.md` as source text).

## 5. Premium / App Store setup

- [ ] Create the auto-renewable subscription in App Store Connect.
- [ ] Confirm the App Store product ID matches the build config value.
- [ ] Add localized subscription display name/description in App Store Connect.
- [ ] If temporary access is needed, create subscription Offer Codes for the same Premium product.
- [ ] Validate purchase, restore, and offer-code redemption flows in sandbox/TestFlight.

## 6. Documentation for review

- [x] `APP_REVIEW_NOTES.md` updated for Premium backup positioning.
- [x] `PRIVACY_POLICY.md` updated for local-first plus optional Premium backup.
- [x] Beta checklist updated.
- [x] `APP_STORE_CONNECT_SUBMISSION_TEMPLATE.md` updated.
- [x] `README.md` updated with Premium setup notes.

## 7. Testing and quality gate

- [x] Simulator build succeeds after Firebase/Auth/StoreKit integration.
- [x] Settings screen renders with Premium-gated cloud backup messaging.
- [x] Latest Wordbook/navigation smoke tests passed on the `iPhone 17` simulator.
- [ ] Validate Sign in with Apple against a simulator/device signed into an Apple ID with 2FA enabled.
- [ ] Validate Firestore backup and restore with a real Premium entitlement in sandbox/TestFlight.
- [ ] Re-run full XCTest suite and separate any unrelated existing failures from release blockers.

## 8. App Store Connect pre-submit actions

- [ ] Add app description, keywords, support URL, marketing URL.
- [ ] Add App Privacy questionnaire answers aligned with `PRIVACY_POLICY.md`.
- [ ] Add review notes from `APP_REVIEW_NOTES.md`.
- [ ] Upload required screenshots for iPhone and iPad.
- [ ] Add test instructions for TestFlight testers.
- [ ] Submit first beta build to TestFlight internal testing, then external testing if needed.
