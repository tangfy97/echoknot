# Echoknot

Echoknot is a capture-first vocabulary pocket app for language learners.

## Product Focus
- Capture words quickly with context from real life.
- Use AI auto-fill for natural sample sentences and translations.
- Revisit words through short AI-generated stories.
- Keep your vocabulary list stored locally in browser storage.

## UI Direction
The interface follows a calm Nordic-inspired visual system:
- Main palette: dark gray text on light gray backgrounds.
- Emphasis palette: muted orange for CTA and active controls.
- Cards: rounded corners, `border-gray-200`, and `shadow-sm`.
- Typography: strong H1 hierarchy, softer secondary text in gray (`text-gray-500`), readable line-height.
- Layout: generous paddings and breathing space so content never touches edges.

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
- If quota is exhausted, Echoknot disables AI buttons to prevent repeated failing calls.

## Build
`npm run build`
