# Changelog

## 2.1 (20)

- A clearer Premium. The paywall plays a story preview with each word marked as it's read, puts
  Free and Premium side by side, and shows both plans with the trial and the yearly saving. The
  terms sit under the button. After buying, a welcome screen shows what's open and turns on
  backup.
- Premium features are labelled where they are: Listen on every story, a lock on locked ones,
  "N left today" under full entries, "Get more" under stories, and a Premium row in Settings with
  "Try free" when the trial is available.
- Listening starts at once (the audio session no longer blocks the screen).
- Chinese translations for the new Premium strings.

## 2.1 (19)

- Echoknot Premium, yearly or monthly, through the App Store. The yearly plan starts with a free
  week. The paywall shows what Premium opens: listening, full word entries, backup.
- Listen: tap the speaker by a word or its example to hear it (free). Premium reads whole stories
  aloud, marking each word as it's read, at normal or slow speed. Voices are the iPhone's own.
- Full entries (grammar, phrases, origin) have their own daily limit: 5 free, 200 with Premium.
  Quick fills stay at 30 a day.
- Running out of stories or full entries offers Premium. After buying, one step turns on backup.
- Premium counts during Apple's billing grace period, on the device and on the server.
- Fixed: 2.0 builds without a local product id showed no Premium at all; the ids are now in code.

## 2.0 (18) follow-ups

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
