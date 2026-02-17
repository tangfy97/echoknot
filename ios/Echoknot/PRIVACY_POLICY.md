# Echoknot Privacy Policy (Local-First Beta)

Effective date: February 16, 2026

Echoknot is designed as a local-first language learning app.

## 1. Data we store
When you use Echoknot, the app stores the following on your device:
- Knots you create (word, translation, sample sentence, context, tags, AI context if generated)
- App preferences (language settings, onboarding flags, UI preferences)

This data is stored locally on your device and is not automatically synced to an Echoknot cloud account in this beta.
Local snapshots are encrypted at rest (AES-GCM) with a device key stored in iOS Keychain.

## 2. Data sent over network
Echoknot only sends data over network when you explicitly use AI features.

When AI features are used, the text necessary to complete the request is sent to the configured AI processing provider over HTTPS, and the generated response is returned to your app.

Supported providers in this build:
- Groq (OpenAI-compatible endpoint)
- Alibaba Cloud DashScope Qwen (OpenAI-compatible endpoint)

If Qwen is enabled, the app performs a lightweight IP-country detection request (for endpoint routing) and only uses Qwen when IP country resolves to China (`CN`).

AI-triggered actions include:
- Auto-fill while creating a knot
- AI expansion after saving a knot
- Echo story generation

## 3. No account required in this beta
- No login is required.
- No account profile is required.
- No always-on cloud sync is enabled in this beta.

## 4. Export and control
You can export knots and favorite echos from the Settings page as a JSON file for backup or migration purposes.

## 5. Future cloud features
Echoknot may add optional account-based cloud sync in a future release. If cloud services are introduced, we will update this policy and request any needed consent.

## 6. Children and sensitive data
Echoknot is intended for language learning content. Please avoid entering highly sensitive personal information into knot content.

## 7. Contact
For privacy questions, contact the app publisher through the support channel listed on the App Store listing.
