# Changelog

## 2.2 (33)

Words from a photo.

- The camera in Today's field takes a photo of a menu, a sign or a page, or opens one you have. Its
  words light up and those already in your wordbook are marked, in any of their forms.
- Tap a word to add it. Its sentence is kept as where you met it, and its meaning comes in under the
  photo. A misread word can be corrected first.
- The text is read on the iPhone; the photo is neither sent nor kept.

## 2.2 (32)

Four small new things, and fixes from an audit of the whole app.

New:

- Match words (Today): tie each word to its meaning by drawing a thread, or tap both. Five of your
  words a round, other words the next. Nothing is scored or scheduled.
- Share a word as a picture: the word, its meaning and its sentence on a page of the wordbook
  (a word's page → More → Share).
- Listen to the wordbook: Play in Wordbook reads the list aloud, each word, a pause to recall it,
  then its meaning. It follows the filter and order shown and goes on from where it stopped.
- Echo swaps in other words with one tap, those not yet in a story first, and offers fresh words
  after each story.

Fixed:

- Fill with AI in the capture sheet did nothing when AI was off, and a paywall opened from a word
  inside a story closed that word. Each sheet now answers for itself, and allowing AI goes on with
  what you asked for.
- Open word, from a word in a story, opened the page in a sliver; it now takes the whole sheet, and
  its similar words open too.
- Stories and examples mark a word's other forms: "nodigt … uit" for uitnodigen, "vergeet" for
  vergeten. Chinese and Japanese words are marked at all; they never were.
- schon and schön, ano and año are different words: both can be saved, and a shared one is no longer
  lost. Typing "de fiets" finds fiets. AI's spelling never turns a word into one you already have,
  and the capture sheet says when a word is already saved.
- Words saved while AI was off are filled as soon as it's allowed.
- Slow and Normal speed go on from the same word instead of starting the story again. A call pauses
  the reading, as do unplugged headphones.
- Today turns at midnight, and its meanings hide again.
- Echo offers words from a language that has enough of them, and picks up new words.
- Listen says a noun with its article everywhere.
- The capture control keeps a word being typed in the capture sheet.
- VoiceOver names every form field. The whole Practice row is tappable. Export is off while there's
  nothing to export.

## 2.2 (31)

A capture control, and a pass over every screen.

- Capture a word from Control Center, the Lock Screen or the Action button: it opens Echoknot
  with the cursor in Today's field.
- A similar word you haven't saved is now a chip with a plus: tap it to add the word.
- A word's page no longer shows an empty Origin (or Example, or Where you met it) card.
- Tapping a word in a story opens a sheet just as tall as the word needs.
- Settings' counts and chosen voice are easier to read (they were below the contrast text needs).
- Echo and Settings share Today's margins, and Echo's word chips are set in the words' serif.
- VoiceOver reaches Listen on the knot of the day.

## 2.2 (30)

Echoknot in iPhone search and Siri.

- Saved words appear in iPhone search (swipe down on the Home Screen): search a word or its
  meaning, tap it, and its page opens.
- Siri and Shortcuts: "Add a word to Echoknot" saves a word, filled by AI like any other, and
  "Echoknot knot of the day" says today's word and its meaning. Both also sit in Spotlight and
  can go on the Action button.

## 2.2 (29)

Save words from any app, and widgets that use their space.

- Share to Echoknot: select text in Safari, Notes or any app → Share → Echoknot. One word goes
  straight in; from a sentence, tap the word to keep and the sentence becomes where you met it.
  The word joins Today, filled by AI, the next time Echoknot opens. Free.
- Widgets: the small one is the day's word alone, set as large as it fits; the medium one is a
  sentence, the word's example with the word marked (or the day's saying); a new large one holds
  both the example and the saying.

## 2.2 (28)

A Home Screen widget.

- Knot of the day on the Home Screen (small and medium) and the Lock Screen: the same word and
  saying as Today, changing at midnight without opening the app. Tapping it opens the word.
  Free for everyone.
- The palette, type and knot mark moved to Shared/Palette.swift so the widget uses the app's own.

## 2.2 (27)

Export for Anki.

- Premium: Settings → Your data → Export for Anki saves every word that has a meaning as a CSV
  file Anki imports into an "Echoknot" deck, with the word on the front, the meaning on the back,
  then the example, its meaning and where you met the word. Tags carry over, with the language
  and "echoknot". Without Premium the row opens the paywall, which lists it under Free and Premium.

## 2.2 (26)

Today, the story reader and one visual signature.

- Today teaches: the knot of the day hides its meaning until you tap, so you try to recall it
  first, and a new Recall group brings back up to three earlier words, those saved 1, 3, 7, 14 or
  30 days ago first. A knot mark divides what you captured from what to learn; the saying is
  larger.
- Stories open on their own page, set larger with the words marked. Tap a marked word to see its
  knot without leaving the story; the player sits at the bottom, and the word being read is marked
  as it's spoken. A new story opens here as soon as it's written.
- Marked words have rounded marks instead of square ones (iOS 18 and later).
- The app's two linked rings appear where a book would put an ornament: empty states, Today's
  section break and the end of a story.
- A new app icon: the same two linked rings, in light, dark and tinted.
- Dark mode: cards stand clearly off the page, sheets sit a step lighter than the page behind,
  and footers and empty states use the app's warm gray instead of the system's. The knot editor's
  fields sit on the app's warm cards in both appearances instead of the system's gray.

## 2.2 (25)

UI/UX audit fixes.

- Accessibility text sizes: the paywall's plans, terms and links join the page instead of a bar
  that covered the screen; Settings rows drop their symbols so titles keep whole words, and Level
  lists its three choices instead of a cut-short menu; Today puts the field first; Wordbook
  stacks a word's meaning under it only at these sizes, every row alike.
- The app follows the system appearance; the in-app Theme setting and its Appearance heading are
  gone.
- Echo counts only words with a meaning toward a story, so it never opens on a disabled button.
- Without Premium, a knot's page offers one locked "Check a sentence" button instead of a field.
- Spinners take their symbol's place, so "Add grammar and more" and Check no longer grow.
- The streak's place on Today is kept, so the saying doesn't rewrap when it first appears.
- Settings → AI shows full entries left today beside fills and stories; the Premium row drops its
  subtitle.
- Onboarding ends on Today with the cursor in the field.
- Phrases have a listen button. Usage, notes and origin show typographic quotes.
- The paywall's examples are in the learning language, their meanings in the interface language.
- Wordbook's day titles leave out the current year. "Practice" in US spelling.

## 2.2 (24)

- Listening to stories is free, in the device's voice. Premium reads words, examples and stories
  in natural voices (Microsoft Azure AI Speech), with
  each word marked as it's read. Settings → Voice offers three voices per language and the
  device's own; tapping one plays a short line in it, and anyone can try them.
- A spinner stands in for the play button while a reading loads; anything that fails falls back
  to the device's voice.
- The paywall's preview reads the same lines in the iPhone's voice and each natural voice, to
  compare; its table lists natural voices. After a free listen, a story offers its natural voice.
- The AI consent, Settings → AI and the privacy policy name Microsoft Azure.
- Uses the server's `speak` route (tang-spark.no, deployed 4 December 2026), with
  `AZURE_SPEECH_KEY` and `AZURE_SPEECH_REGION` set on Netlify.

## 2.1 (23)

- Premium: practise a story's words. Each comes back in a new sentence with the word left out;
  fill them in from memory, then check. A second AI read drops exercises it doubts.
- Premium: write your own sentence on a knot's page. AI corrects it with as few changes as
  possible, says why for each, and the result can become the knot's example.
- The paywall and welcome screen show recall practice and sentence checks.
- Undo after "Use as example" puts the old example back.
- Answers, your sentence, and the editor's word and example open a Latin keyboard for
  languages written in Latin letters, so Return submits instead of committing pinyin.
- A knot's page shows its changes at once. A page opened from Today no longer jumps back to
  the top and loses what was typed when the knot changes.
- "Forms" on a knot's page is translated.
- Needs the server from tang-spark.no with the `practice` and `check` routes.

## 2.1 (22)

- The paywall selects a plan that loaded, so Subscribe works even if one plan is missing.
- Editing a knot shows each field's name above its value, and Cancel or a swipe down asks
  before dropping changes.
- The latest story can be deleted with a swipe, like earlier ones.
- AI errors offer Try again; limit alerts offer See Premium.
- The story's Listen lock matches the other Premium locks; Echo's word chips show articles.
- Settings counts AI fills and stories left, as the rest of the app does.
- The word picker's Cancel puts back the words you had; Clear moved to the bottom.
- Today's field has a 3:1 outline; plan tiles have a visible edge; the add arrow and an
  example's listen button fit at the largest text sizes.

## 2.1 (21)

- Things move where they go instead of jumping. A word you add travels from the field into
  today's words. A knot opens out of its chip or card on Today and closes back into it (iOS 18
  and later). AI's meaning and new sections settle into a knot's page; Wordbook rows move when
  sorted or filtered; a new story takes the latest card while the old one moves down; word
  chips in Echo close the gap a removed one leaves. Counters roll. Reduce Motion cross-fades.
- Similar words already in your wordbook are chips that open them; the rest are plain words.
- Small controls have 44-point tap areas: removing a word in Echo, the story's favourite, share,
  speed and stop, and the add button on Today.
- VoiceOver reads a Premium-locked "Add grammar and more" as Premium, and the lock grows with
  the text size.
- The keyboard stays down after opening a knot from Today.
- The story's Translation arrow matches its label and turns as it opens.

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
