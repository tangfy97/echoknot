# Echoknot Monorepo

This repo now separates the two product surfaces clearly:

## Structure
- [`ios/`](ios/)
  Native iOS app source, Xcode project, SwiftUI views, StoreKit, Firebase sync, and iOS-specific docs.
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
