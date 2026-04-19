# Echoknot iOS App Review Notes

Last updated: April 19, 2026

## App purpose
Echoknot helps users capture and review language-learning "knots" (word + meaning + usage + memory anchor) and generate review stories.

## Sign-in and account
- No sign-in required.
- App is fully usable in local mode without login.
- Sign in with Apple is only shown after the user has an active Premium subscription entitlement.
- Premium entitlement may also be unlocked temporarily through an App Store subscription Offer Code.

## Local data handling
- Knots and app settings are stored locally on device.
- Primary local store: Application Support JSON snapshot (encrypted at rest with AES-GCM).
- Resilience fallback: backup JSON snapshot + UserDefaults fallback.
- Encryption key is stored in iOS Keychain (device-only, after first unlock).
- Users can export knots and favorite echos from Settings as JSON or PDF.
- Users can also export from the Dashboard "All knots" card (share/export icon).
- Users can delete all local data and reset app state from Settings ("Start over").
- Free tier remains local-only unless the user explicitly unlocks Premium and signs in.

## Network usage
- Core knot capture/review works offline once app is installed.
- Network is only required for optional AI features.
- AI provider is configurable:
  - Groq: `https://api.groq.com/openai/v1/chat/completions`
  - Alibaba Cloud DashScope (Qwen): `https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions`
- Qwen is IP-gated: the app only routes to Qwen when detected IP country is China (`CN`), otherwise it falls back to Groq.
- AI actions are explicitly user-triggered:
  - Auto-fill word draft
  - Post-save word expansion
  - Echo story generation
- AI output level can be user-configured:
  - Beginner (`A2`)
  - Intermediate (`B1-B2`)
  - Advanced (`C1`)

## Language option behavior
- English UI does not offer `English` as a learning language.
- Chinese UI (`zh-CN`, `zh-TW`) does not offer `Chinese` as a learning language.
- `Chinese` learning language is explicitly labeled as `Simplified, Mainland China`.
- `Swedish` is supported as a learning language.

## Appearance
- App supports explicit `Light` and `Dark` modes.
- Users can switch mode from a top-right sun/moon button.
- Appearance mode is saved in app settings.

## Paid content / subscriptions
- App includes an auto-renewable Premium subscription.
- Premium unlocks optional cloud backup/sync only.
- Core vocabulary capture and review remain usable without subscription.
- Offer Codes may temporarily unlock the same Premium entitlement.

## Reviewer test guidance
1. Launch app and choose a learning language.
2. Add at least one knot from the Add screen.
3. Open Settings and verify:
   - Local-first / Premium backup note
   - Export buttons for JSON and PDF
   - "Start over" reset action
   - Cloud backup card:
     - free users see Premium upgrade / redeem / restore actions
     - entitled users can sign in with Apple and sync
4. Verify language option rules:
   - English UI hides `English` as a learning option
   - Chinese UI hides `Chinese` as a learning option
5. Verify appearance switch:
   - Use the top-right sun/moon button to switch Light/Dark mode
6. Open Dashboard and verify:
   - "All knots" card share icon offers JSON/PDF export
7. Open Echo and generate a story after selecting at least 3 knots (AI key/network required).

## Notes for App Store Connect "Review Notes"
Use this summary:

"Echoknot is fully usable without login in local-only mode. A Premium subscription unlocks optional cloud backup/sync, and only entitled users are shown Sign in with Apple for that feature. Core knot capture/review works without subscription. User data is stored on-device with encrypted local snapshots by default. AI features are optional and only run when a user taps AI actions. Users can export local knots and favorite echos from Settings or Dashboard as structured JSON or readable PDF."
