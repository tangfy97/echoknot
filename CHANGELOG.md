# Changelog

## Next build

- Chinese translations for "Add grammar and more", "Usage", and the word field's VoiceOver labels,
  which 2.0 (18) shows in English.
- App Store screenshots from the current design (`scripts/storeshot.swift`,
  `scripts/storeshot-seed.py`, docs/APP_STORE.md).

## 2.0 (18)

A rebuilt app.

- New design: native tabs and glass controls, Dynamic Type everywhere, one clay accent, paper and
  ink colours with increased-contrast variants. Today opens on one field that looks a word up as
  you type and adds it on Return; then today's new words, the knot of the day and a saying.
- Wordbook reads like a book's index: one line per word.
- New app icon (two linked speech bubbles: a word and its echo) with light, dark and tinted
  versions.
- Capture saves on Return; AI fills the meaning and an example in a moment and fixes the word's
  spelling ("AUtO" becomes "de auto"). Grammar, phrases and origin are one tap away on the knot.
  Fills interrupted by closing the app finish on the next launch.
- Echo starts with words already chosen; one tap writes a story.
- AI asks first, and runs through Echoknot's server with fair daily limits per device.
- Knots and stories are stored one by one (SQLite) and back up one by one: no size limit, and an
  edit on one device never overwrites another device's work.
- Import from a JSON export; export as JSON or PDF.
- Delete your account in Settings.
- Simplified and Traditional Chinese follow the iPhone's language settings.

## 1.3 (17)

The last 1.x release.
