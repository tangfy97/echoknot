# Echoknot iOS (SwiftUI)

This folder contains a native SwiftUI implementation that mirrors the web app's feature set and user flow:
- Dashboard with recent preview, grouped knot list (date/anchor), story card toggle, details sheet, delete confirmation
- Add flow with AI auto-fill, memory anchor quick picks, and post-save AI expansion
- Echo flow with quick selectors (recent/yesterday/random/top anchors), min-3/max-8 rule, highlighted generated story
- Settings for learning language, app language, dashboard toggles, reliability/cost notes, walkthrough replay
- First-run walkthrough overlay with the same step ordering and route transitions
- Persisted state snapshot (`vocab + settings`) with versioned Application Support JSON, ordered writes, `state.backup.json` recovery copy, and UserDefaults fallback
- iOS-first visual refresh using Liquid Glass style cards/pills/material layers
- On-screen app logo badge in the root container for consistent brand presence

## Setup

1. Create an iOS App target in Xcode (SwiftUI lifecycle).
2. Add all Swift files from this folder to the target.
3. Add Info.plist keys:
   - `GROQ_API_KEY` (String)
   - `GROQ_MODEL` (String, optional, defaults to `llama-3.1-8b-instant`)
4. Build and run on iOS 17+.

## Notes

- AI quota detection mirrors the web logic (`rate limit`, `quota`, `429`, etc.).
- Locale behavior matches web: `system`, `en`, `zh-CN`, `zh-TW`.
- Reliability notes are shown once, then hidden after dismissal (`reliabilityNotesSeen` in settings).
- AI cost warning can be opened from the sparkle icon next to Echo story generation.

## Beta Release Docs

- `BETA_RELEASE_CHECKLIST.md`: preflight and App Store Connect submission checklist
- `APP_REVIEW_NOTES.md`: copy-ready reviewer notes and test guidance
- `PRIVACY_POLICY.md`: local-first privacy policy text for hosting/App Store disclosure
- `APP_STORE_CONNECT_SUBMISSION_TEMPLATE.md`: metadata/review fields to fill before upload
