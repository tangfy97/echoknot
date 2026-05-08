# Echoknot Privacy Policy (Local-First with Optional Premium Backup)

Effective date: May 8, 2026

Echoknot is designed as a local-first language learning app.

## 1. Data we store
When you use Echoknot, the app stores the following on your device:
- Knots you create (word, translation, sample sentence, context, tags, AI context if generated)
- Favorite echoes and exported review material you choose to keep
- App preferences (language settings, onboarding flags, UI preferences, streaks, daily AI counters, sync timestamps)

This data is stored locally on your device by default.
Local snapshots are encrypted at rest (AES-GCM) with a device key stored in iOS Keychain.

## 2. Data sent over network
Echoknot only sends data over network when you explicitly use AI features.

When AI features are used, the text necessary to complete the request is sent to the Echoknot AI backend over HTTPS, and the generated response is returned to your app.

The backend processes AI requests using Alibaba Cloud DashScope Qwen.

Provider API keys are stored on the backend, not in the iOS app bundle.

AI-triggered actions include:
- Auto-fill while creating a knot
- AI expansion after saving a knot
- Echo story generation

## 3. Free tier and optional Premium
- No login is required.
- The free/base tier works in local-only mode.
- Premium raises daily AI usage quota and unlocks optional cloud backup/sync.
- If you purchase Premium, or redeem an eligible App Store subscription Offer Code for Premium, you may choose to sign in with Apple and enable cloud backup.
- Cloud backup is optional. It does not start automatically for free users.

## 4. Optional account and cloud backup
If Premium backup is enabled and you sign in:
- An Apple-authenticated account identifier is used through Firebase Authentication.
- Your app data may be backed up to Firebase Cloud Firestore for restore/sync purposes.
- Cloud backup is only available while Premium entitlement is active.

We do not require cloud backup for normal app use.

## 5. Export and control
You can export knots and favorite echos from the Settings page as JSON or PDF for backup, migration, or personal review.

## 6. Children and sensitive data
Echoknot is intended for language learning content. Please avoid entering highly sensitive personal information into knot content.

## 7. Contact
For privacy questions, contact the app publisher through the support channel listed on the App Store listing.
