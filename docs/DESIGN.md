# Echoknot interface

Echoknot follows the TangSpark design language set by MaskCopy (`~/Documents/Maske/docs/DESIGN.md`):
native controls and materials, short labels, no explanation paragraphs, and all custom styling in
`Features/Shared/Theme.swift`. This file records how that language applies here. If a screen needs
something this file doesn't cover, add the rule here in the same change.

## Palette

Paper, ink and one warm accent (clay). Everything else is the system's. Every colour has a
light, dark and increased-contrast value in `Shared/Palette.swift`; text pairs pass 4.5:1 in all four.
In dark mode a card sits a clear step above paper, and a sheet (elevated) a step above the page
behind it, with its cards a step above again (`darkElevated`). Secondary text that the system
would draw gray (list footers, empty states) takes `muted`: footers set it on their text, empty
states through `emptyStateStyle()`. Never set it as a page-wide foreground style: system controls
such as steppers draw their fills from it.

| Role | Use |
|---|---|
| `paper` | Page background behind lists and forms |
| `card` | Content groups and list rows |
| `ink` | Primary text |
| `muted` | Secondary text |
| `hairline` | Separators and outlines |
| `clay` | The accent: tint, the prominent action, the selected tab |
| `onAccent` | Text and symbols on a clay fill |
| `highlight`, `highlightInk` | A knot's word inside an example or story: a rounded mark, like a highlighter (`Highlight.text` + `.markedWords()`), the word being read aloud in clay |
| part-of-speech hues | Only next to the part-of-speech label, never alone |

## Material and controls

- iOS 26+: the main action is `.glassProminent` tinted clay; secondary actions `.glass`; related
  controls sit in one `GlassEffectContainer`; a screen's bottom action uses `safeAreaBar`.
  iOS 17–25: `.borderedProminent` / `.bordered` and a `.bar` background.
- Controls are capsules or circles. Content groups have a 24 pt continuous radius.
- Content (knots, examples, stories) sits on `card`, never on glass.
- One inset for every screen: `Metrics.margin` (20 pt). Don't write the number. Grouped lists
  and forms take it with `.groupedMargins()`, so their cards share an edge with Today's.
- Values beside a row title (counts, the chosen voice) are `muted`, never the system's gray, which
  is under 4.5:1 on `card`.
- Rows with symbols use `.labelStyle(.iconColumn)` so titles share one edge. In a group, every row
  has a symbol or none does.
- Group titles are `GroupTitle` (subheadline, semibold, `muted`): `Section(titled:)` in lists, the
  same view above Today's groups.
- A field whose value is longer than a word stacks under its title (`FieldBlock`); word forms sit
  beside their title, in serif `ink`.

## Sheets that ask

A page behind a sheet can't present until that sheet is gone. So every sheet whose content can open
the paywall or the AI question carries `.hostsRequests()` (`Features/Shared/Requests.swift`), and
`requestAIConsent` takes what to do once AI is allowed.

## The knot mark

The app's signature is the icon's two linked rings, drawn in code (`KnotMark`): the word in ink,
its echo in clay, over at the top crossing and under at the bottom, with paper gaps. It is used
sparingly, only where a book would put an ornament: the empty states that ask for words (in place
of a symbol), `KnotRule` (hairline, mark, hairline) as a section break on Today, and the end of a
story or a match round. Never as a bullet, button or badge, and never more than once on a screen.

## Type

System text styles only, so Dynamic Type works everywhere; no fixed sizes and no in-app text size.
A knot's word and story text use the serif design (`Font.knotWord`, `.knotTitle`, `.story`); a
story on its own page is set a step larger (`.reading`, title3) with open leading.
Screen titles are compact and inline; onboarding and the consent page keep a leading title, as
key moments.

## Screens

- Tab screens carry no title: the tab bar names them. Today, Echo and Settings hide the navigation
  bar; Wordbook keeps it only for its filter and + buttons.
- **Today**: no date. The head is the day's saying, built in per learning language
  (`Domain/Sayings.swift`, no AI): serif italic title3 with its opening quote hung in the margin in
  clay (title2), the meaning under it in subheadline `muted`, and the streak (flame and number, headline, clay)
  at the top right (its place kept while it's 0, so the saying never rewraps). Then the one entry point: a capsule field (card fill, soft shadow, clay outline
  when focused) with a magnifier, an everyday word as placeholder, the language menu and a glass
  send button. Typing looks the word up: its matches replace the rest of the page. Return adds it
  (or opens it if it's already saved); the field clears and keeps focus, and AI fills the basics.
  Below: today's new words as capsules (Wordbook has the full history), then a `KnotRule` and what
  to learn. The knot of the day (from knots saved before today, so it holds all day): the word in
  `knotTitle` with a listen button, its part of speech and its example in the open; its meaning and
  the example's translation blurred until the learner has tried to recall them. Recall: up to three
  earlier words, those saved 1, 3, 7, 14, 30… days ago first (spaced, from save dates alone), each
  with when it was saved and its meaning blurred. The first tap reveals, the next opens the knot;
  VoiceOver hears neither hidden text and gets "Show meaning" as the hint. 28 pt between groups.
  Match words is a clay text button on the Recall title's line, or on its own when there's nothing
  to recall. Scrolling dismisses the keyboard. At accessibility sizes the field comes first and the
  saying ends the page. Onboarding ends here, with the cursor in the field.
- **Words from a photo**: with nothing typed, the field's button is a camera (take a photo or choose
  one); typing turns it back into send. The photo fills a full screen, to pinch and pan. When its
  text is read, everything but the text dims, and saved words take a clay mark. A tap finds the
  nearest word and outlines it. One card floats at the bottom: a new word in an editable serif title2 with
  Listen and Add over its sentence, or a saved one with its meaning, which opens its page. Nothing
  picked: a small capsule, "Tap a word". The marks are the same in light and dark, as the photo is.
- **Match words**: a full screen from Today, five words (three at accessibility sizes) in serif on
  the left, their meanings in another order on the right, each card with a pin on its inner edge.
  Drawing from one card to another, or tapping both, ties them: a clay thread from pin to pin that
  passes over earlier ones with a gap of paper, as the rings of the knot mark do, and both cards
  turn `highlight`. A wrong try is a dotted `muted` thread that fades. When all are tied, the knot
  mark and Another round. No score, timer, streak or schedule.
- **Word card** (Share on a word's page): a 4:5 picture, always light and at the default text size:
  word, meaning, the example with the word marked, the knot mark and the name at the foot.
- **Wordbook**: a plain list on paper, like a book's index: one line per word (serif word, meaning
  at the end of the line, cut short; stacked at accessibility sizes), hairline separators, sticky
  day or letter titles (no year for this year's days). Search, a sort-and-filter menu, Listen and Capture. While Listen
  reads the list, the row being read turns `card` with its word in clay and stays centred.
- **Knot**: one column, most useful first. The word, its meaning (title2) and part of speech ·
  language sit on paper as the page title. Then titled cards: Example (serif title3, translation
  under it), Forms (a two-column grid, name in footnote over the form in serif; one column at
  accessibility sizes), Usage (the tip and notes as short paragraphs), Phrases (each with a listen
  button), Your sentence (without Premium, one locked button and no field), Origin, Where you
  met it; similar words as capsules on paper: a saved one filled (it opens the word), the rest
  outlined with a clay plus (a tap adds the word, which then fills like any capture). A section
  with nothing in it is left out, never shown as an empty card. Capture fills only the basics; "Add grammar and more"
  asks for the rest. Edit in the toolbar; Refill and Delete in its menu.
- **Capture**: a form; Save (or Return) saves, AI fills empty fields afterwards. Fill with AI fills
  the form before saving.
- **Echo**: the chosen words as capsules, with Change and a shuffle that swaps in others, then the latest story (its opening, words marked) and
  earlier stories; each opens the reader. Write a story is the bottom action, and the new story
  opens in the reader as soon as it's written.
- **Story reader**: a page of a book on paper at reading width. The story in `.reading` with its
  words marked; tapping a marked word opens a glance at its knot (a medium sheet: word, listen,
  part of speech, meaning, example, Open word; the sheet is as tall as that and no taller, and full height once the word's page is open), and VoiceOver gets each word as an action. Then the
  translation behind a quiet disclosure, the knot mark with the date under it, and Practice. The
  player is the bottom bar: Listen (prominent), and while it plays, Slow and Stop as glass circles;
  the word being read is marked in clay. Favorite in the toolbar; Share and Delete in its menu.
- **Settings**: a native form, a symbol on every row; links out end in an arrow. No appearance
  setting: the app follows the system's light and dark.
- **Voice** (Settings → Voice): a ringtone list. The natural voices by first name, then the
  device's own voice named by the device ("iPhone"). Tapping a row plays the same everyday line in
  that voice (recordings ship in the app, so trying needs no network or Premium) and, when it's
  open, chooses it; a second tap stops it. The speaker fills while it plays, the check marks the
  voice that reads now, so without Premium or AI the check stays on the device. Without Premium the
  header carries the lock badge and the footer one Unlock button. No descriptions of voices.
- **Selling a voice**: no pop-ups and no autoplay. After a free listen in the device's voice ends,
  the reader fades in one clay row, "Hear it in a natural voice" with the lock badge, which
  opens the paywall. The paywall's preview card reads the same lines in each voice, one capsule per
  voice (the device's first); the one playing is filled and its icon is Stop.
- **Loading a reading**: a natural voice takes about a second the first time. The play control
  shows a spinner in its place until audio starts; it never moves or changes size.
- **Paywall**: one sheet for every entry point, opened at the feature that led there. It shows
  before it tells: a preview that plays, then a Free vs Premium table, then the plans in a bottom
  bar with one button. The renewal terms sit under the button, never hidden. At accessibility
  sizes the plans end the page instead of a bar. Examples are in the learning language. After buying, one
  welcome screen: what is now open, and backup in one step.
- **Onboarding**: each language also shows its own name in serif, so it's found in any interface
  language.

## App icon

Drawn in code by `scripts/icon.swift` (`drawKnot`; light, dark and tinted): the knot mark itself,
the same two linked rings as `KnotMark` in the app, so the Home Screen and every empty state carry
one sign. The word ring in ink, its echo in clay, horizontal, each passing over the other once.
Line weight is 0.3 of the radius, the heaviest that keeps both crossings readable at 58 px; the
gaps at the crossings are cleared, not painted, so they read on any background, including the
tinted icon's. The paper has a faint top-to-bottom light, since the system draws icons as
objects. It stays in the TangSpark family with MaskCopy and ReceiptPack:
ink, one clay accent, paper gaps where shapes cross. Change the script, not the PNGs;
`docs/design/app-icon-options.png` compares it with the earlier linked speech bubbles.

## Motion

The system owns press feedback and navigation. Springs use `bounce: 0`. Nothing loops, nothing
waits to enter. Reduce Motion falls back to cross-fades.

What the learner acts on moves to where it goes instead of disappearing and reappearing: a
captured word travels into today's words, a knot zooms out of its chip or card (iOS 18), new
content settles in and the rest moves aside. `FlowMotion` in Theme.swift holds the three
timings: `change` for inserts and removals, `travel` for a move, `keystroke` (a quick fade, no
movement) for anything that follows typing.

## Accessibility sizes

Controls drop decoration (symbols, dividers) before they would clip; side-by-side groups stack
(`ViewThatFits`). Row symbols go (`.iconColumn`), and a menu picker whose value would be cut short
shows its choices inline. Nothing truncates without a way to the full text.
