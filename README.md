# Echoknot

Echoknot is a capture-first vocabulary pocket app for language learners.

## Product Story
We built Echoknot as expats learning new languages. We struggled to keep random words from random moments. Echoknot is not flashcards, not a dictionary, not a vocabulary book. It is your daily life moments captured in the language you want to express.

## What It Does
- Capture words quickly with meaning, usage, and a memory anchor.
- Auto-fill natural examples with Gemini.
- Organize knots in compact grouped lists (by date or by anchor).
- Open any knot in a detail modal for full context.
- Build Echo stories from selected knots to control AI cost.

## UX Features
- First-time walk-through with short workflow demo.
- Info hint buttons beside key actions for context-aware help.
- Home "Our Story" section with replayable onboarding.
- Optional "Recent Knots" preview toggle in Settings.
- Multilingual UI: English, Simplified Chinese, and Traditional Chinese (Taiwan).
- Language mode supports `System default` for future iOS/Android system-language flow.

## Visual Direction
Nordic-inspired glassmorphism interface:
- Frosted windowpane cards (`backdrop-blur`, translucent surfaces).
- Soft layered backgrounds with subtle glow blobs.
- Main tone: dark gray text on light gray/ice backgrounds.
- CTA tone: muted orange (not high-saturation).
- Rounded cards, thin borders, soft shadows, generous spacing.

## Echo Cost Controls
- Manual knot selection before generating stories.
- Quick shortcuts:
  - Recent 5
  - From Yesterday
  - Random 5
  - By top anchor
- Story generation uses max 8 selected knots for cost control.

## Reliability Architecture
- Storage uses IndexedDB as primary store with localStorage fallback.
- App state persists as a single snapshot (`vocab + settings`).
- Writes are serialized to avoid race conditions during concurrent updates.
- Quota failures disable AI actions until quota resets.

## Run Locally
Prerequisite: Node.js

1. Install dependencies:
   `npm install`
2. Create `.env.local` with your Gemini key:
   `VITE_GEMINI_API_KEY=your_key_here`
3. Start development server:
   `npm run dev`

## AI Usage and Cost Notice
- Auto-fill and story generation call Gemini API.
- Free-tier quota can be exhausted.
- Depending on your Google AI account billing settings, paid usage may apply.

## Build
`npm run build`
