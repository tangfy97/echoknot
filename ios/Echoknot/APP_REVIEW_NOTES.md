# Echoknot iOS App Review Notes

Last updated: February 18, 2026

## App purpose
Echoknot helps users capture and review language-learning "knots" (word + meaning + usage + memory anchor) and generate review stories.

## Sign-in and account
- No sign-in required.
- No account creation flow.
- App is fully usable in local mode without login.

## Local data handling
- Knots and app settings are stored locally on device.
- Primary local store: Application Support JSON snapshot (encrypted at rest with AES-GCM).
- Resilience fallback: backup JSON snapshot + UserDefaults fallback.
- Encryption key is stored in iOS Keychain (device-only, after first unlock).
- Users can export knots and favorite echos from Settings as JSON or PDF.
- Users can also export from the Dashboard "All knots" card (share/export icon).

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

## Paid content / subscriptions
- No in-app purchases.
- No subscription paywall.

## Reviewer test guidance
1. Launch app and choose a learning language.
2. Add at least one knot from the Add screen.
3. Open Settings and verify:
   - Data & privacy local-first note
   - Export buttons for JSON and PDF
4. Open Dashboard and verify:
   - "All knots" card share icon offers JSON/PDF export
5. Open Echo and generate a story after selecting at least 3 knots (AI key/network required).

## Notes for App Store Connect "Review Notes"
Use this summary:

"Echoknot is local-first and does not require login. User data is stored on-device with encrypted local snapshots. Cloud sync is not enabled in this build. AI features are optional and only run when a user taps AI actions. AI provider is configurable (Groq or Alibaba Cloud Qwen). Users can export local knots and favorite echos from Settings or Dashboard as structured JSON or readable PDF."
