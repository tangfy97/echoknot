# Known issues

Open problems, with what would close them. Remove an entry in the change that fixes it.

## Waiting on a release or the owner

- **App Check is in monitor mode.** The server accepts requests without a valid token so 1.x keeps
  working. When most users run 2.0, set `ECHOKNOT_APPCHECK_MODE=enforce` on Netlify. Register a
  debug token for development builds first (Firebase console → App Check).
- **The 1.x AI proxy (`/echoknot/api/ai/chat`) is still live** for 1.x (2.0 reached the App Store
  on 2 December 2026). It takes free-form prompts, rate-limited per IP, and spends its own daily
  budget (`legacy-calls`, `ECHOKNOT_LEGACY_DAILY_LIMIT`), so it can't use up API v1's. Once few
  1.x installs are left, set `ECHOKNOT_LEGACY_AI=off` on Netlify (1.x then shows "Update
  Echoknot"), and later remove it.
- **Natural voices need a production Azure resource.** The samples used a free (F0) Speech
  resource, limited to 20 requests a minute. Before 2.2: create a Standard (S0) resource with a
  budget alert, set `AZURE_SPEECH_KEY` and `AZURE_SPEECH_REGION` on Netlify, and deploy the
  `speak` route.
- **`Legacy/` and `AppStateCrypto` stay** until no 1.x installs are left to migrate.
- **App Store Connect** privacy answers and review notes must be entered by hand from
  docs/APP_STORE.md.
- **`web/server.mjs` relays any prompt with the Qwen key** if it is still deployed (Railway). It is
  not maintained; turn the deployment off or remove its `QWEN_API_KEY`.

## Not verified

- Premium purchase and restore against the real App Store, and Premium backup with a real Apple
  account (the simulator walkthrough used the debug anonymous-sync switch).
- 2.1: the yearly trial, Family Sharing and billing grace period in the sandbox; the server's
  grace-period check with a real renewal-info JWS (unit tests use decoded fixtures).
- 2.1: story listening with each language's voice on a device (VoiceOver alongside, interruptions
  by calls).
- On a physical iPhone: App Attest tokens, VoiceOver, frame pacing.
- 2.2 (33): words from a photo on a device: taking the picture, real photos (glare, curved pages,
  handwriting), and Dutch, Norwegian and Swedish on systems whose recognizer doesn't know them.
- The website's privacy section needs the "Words from a photo" paragraph of PRIVACY.md.
- 2.2: natural voices on a device: word marking through a whole story, slow speed, interruptions,
  and the paywall preview for a free user (the simulator walkthrough covered the picker, consent and
  a sentence read by Azure).

## Product

- No spaced repetition: nothing brings a learner back to words due for review. Owner's decision.
- 1.x edits to a word that 2.0 already has don't carry over from the 1.x backup (new words do).
- AI quality depends on Qwen; the enrich prompt asks for accuracy over completeness, so some fields
  can come back empty.
