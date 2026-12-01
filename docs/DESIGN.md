# Echoknot interface

Echoknot follows the TangSpark design language set by MaskCopy (`~/Documents/Maske/docs/DESIGN.md`):
native controls and materials, short labels, no explanation paragraphs, and all custom styling in
`Features/Shared/Theme.swift`. This file records how that language applies here. If a screen needs
something this file doesn't cover, add the rule here in the same change.

## Palette

Paper, ink and one warm accent (clay). Everything else is the system's. Every colour has a
light, dark and increased-contrast value in `Theme.swift`; text pairs pass 4.5:1 in all four.

| Role | Use |
|---|---|
| `paper` | Page background behind lists and forms |
| `card` | Content groups and list rows |
| `ink` | Primary text |
| `muted` | Secondary text |
| `hairline` | Separators and outlines |
| `clay` | The accent: tint, the prominent action, the selected tab |
| `onAccent` | Text and symbols on a clay fill |
| `highlight`, `highlightInk` | A knot's word inside an example or story |
| part-of-speech hues | Only next to the part-of-speech label, never alone |

## Material and controls

- iOS 26+: the main action is `.glassProminent` tinted clay; secondary actions `.glass`; related
  controls sit in one `GlassEffectContainer`; a screen's bottom action uses `safeAreaBar`.
  iOS 17–25: `.borderedProminent` / `.bordered` and a `.bar` background.
- Controls are capsules or circles. Content groups have a 24 pt continuous radius.
- Content (knots, examples, stories) sits on `card`, never on glass.
- One inset for every screen: `Metrics.margin` (20 pt). Don't write the number.
- Rows with symbols use `.labelStyle(.iconColumn)` so titles share one edge. In a group, every row
  has a symbol or none does.
- Group titles are `GroupTitle` (subheadline, semibold, `muted`): `Section(titled:)` in lists, the
  same view above Today's groups.
- A field whose value is longer than a word stacks under its title (`FieldBlock`); word forms sit
  beside their title, in serif `ink`.

## Type

System text styles only, so Dynamic Type works everywhere; no fixed sizes and no in-app text size.
A knot's word and story text use the serif design (`Font.knotWord`, `.knotTitle`, `.story`).
Screen titles are compact and inline; onboarding and the consent page keep a leading title, as
key moments.

## Screens

- **Today** has no title text. It opens like a page: the date (clay, small caps) and a well-known
  saying in the learning language, large serif, with its meaning in `muted`. The sayings are built
  in (`Domain/Sayings.swift`), one a day, no AI. A warm wash at the top of the paper. Then a capture
  field: a capsule input (card fill, `fieldBorder`
  outline, clay when focused) with an everyday word in the learning language as its placeholder,
  the language as a small menu, and a prominent glass send button. Return or send saves; the field
  clears and keeps focus for the next word; AI fills the rest. Then the knot of the day (chosen from
  knots saved before today, so it holds all day) and recent knots. The streak is a small toolbar
  label. The full Capture form is the + in Wordbook.
- **Wordbook**: a native list with search, a sort-and-filter menu and Capture in the toolbar.
- **Knot**: the word and its meaning sit on paper as the page title; example, grammar, details
  and where it was met follow as content groups. Edit in the toolbar; Refill and Delete in its menu.
- **Capture**: a form; Save (or Return) saves, AI fills empty fields afterwards. Fill with AI fills
  the form before saving.
- **Echo**: the chosen words as capsules, then the latest story and earlier stories. Write a story
  is the bottom action.
- **Settings**: a native form, inline title, a symbol on every row; links out end in an arrow.
  Paywall is `SubscriptionStoreView`.
- **Onboarding**: each language also shows its own name in serif, so it's found in any interface
  language.

## Motion

The system owns press feedback and navigation. Springs use `bounce: 0`. Nothing loops, nothing
waits to enter. Reduce Motion falls back to cross-fades.

## Accessibility sizes

Controls drop decoration (symbols, dividers) before they would clip; side-by-side groups stack
(`ViewThatFits`). Nothing truncates without a way to the full text.
