# Echoknot

A vocabulary notebook for iPhone and iPad. Save a word the moment you meet it; AI fills in its
meaning, example and grammar; a few saved words become a short story to read.

- Works without an account. Knots stay on the device, in SQLite.
- AI runs only after the learner allows it, through the Echoknot API on tang-spark.no
  (prompts, daily limits and Premium checks are on the server).
- Premium (App Store subscription) raises the AI limits and adds backup with Sign in with Apple.

## Repository

| Path | What |
|---|---|
| `ios/Echoknot/` | The iOS app (SwiftUI, iOS 17+, XcodeGen). The product. |
| `docs/` | Design, audit, App Store, known issues |
| `firestore.rules` | Firestore security rules (published in the Firebase console) |
| `scripts/check.sh` | Generate the project and run the iOS tests |
| `web/`, `miniapp/`, `packages/` | The 1.x web app and WeChat mini program. Not maintained. |

The server (API v1 and the 1.x AI proxy) lives in the tang-spark.no repository under
`netlify/echoknot/`.

## Build and test

Needs Xcode 26 or later and XcodeGen (`brew install xcodegen`).

```sh
scripts/check.sh
```

`ios/Echoknot/project.yml` is the source of truth for the Xcode project: edit it, then run
`xcodegen generate --spec ios/Echoknot/project.yml`.

## Read next

- [AGENTS.md](AGENTS.md): how the app is put together, for anyone picking up the code
- [docs/DESIGN.md](docs/DESIGN.md): the interface rules
- [docs/APP_STORE.md](docs/APP_STORE.md): releasing
- [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md): what's open
- [PRIVACY.md](PRIVACY.md): what leaves the device, and why
