# Echoknot iOS App Review Notes

Last updated: February 16, 2026

## App purpose
Echoknot helps users capture and review language-learning "knots" (word + meaning + usage + memory anchor) and generate review stories.

## Sign-in and account
- No sign-in required.
- No account creation flow.
- App is fully usable in local mode without login.

## Local data handling
- Knots and app settings are stored locally on device.
- Primary local store: Application Support JSON snapshot.
- Resilience fallback: backup JSON snapshot + UserDefaults fallback.
- Users can export all knots from Settings as JSON.

## Network usage
- Core knot capture/review works offline once app is installed.
- Network is only required for optional AI features.
- AI provider endpoint used by the app: `https://api.groq.com/openai/v1/chat/completions`.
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
   - Export all knots button
4. Open Echo and generate a story after selecting at least 3 knots (AI key/network required).

## Notes for App Store Connect "Review Notes"
Use this summary:

"Echoknot is local-first and does not require login. User data is stored on-device. Cloud sync is not enabled in this build. AI features are optional and only run when a user taps AI actions. Users can export all local knots from Settings as structured JSON."
