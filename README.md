# Echoknot Monorepo

This repo separates the product surfaces clearly. The native iOS app is the launch target; the web app is kept as a separate product surface.

## Structure
- [`ios/`](ios/)
  Native iOS app source, Xcode project, SwiftUI views, StoreKit subscription, optional Firebase sync, Qwen-backed AI proxy integration, and iOS-specific release docs.
- [`web/`](web/)
  Browser app source, Vite config, package files, Railway config, and web-specific docs.

## Working on iOS
Start in:
- [`ios/Echoknot/README.md`](ios/Echoknot/README.md)

## Working on Web
Start in:
- [`web/README.md`](web/README.md)

## Deployment
- iOS: Xcode / App Store Connect flow
- Web: Railway using `web/` as the service root

## iOS launch posture

- The app is local-first and does not require an account by default.
- Production AI requests go through the Echoknot backend proxy at `https://tang-spark.no/echoknot/api/ai/chat`; provider keys must not be shipped in the iOS bundle.
- Premium is an App Store subscription (`com.tangspark.echoknot.premium.monthly`) that unlocks optional cloud backup/sync and higher daily AI quotas.
- Temporary Premium access should be issued with App Store subscription Offer Codes, not client-side invite codes.
- Firebase Authentication and Firestore are only used after a Premium entitlement is active and the user chooses Sign in with Apple for sync.
