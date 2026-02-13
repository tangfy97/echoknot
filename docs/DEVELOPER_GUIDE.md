# Developer Guide (English)

## Overview
Echoknot is a Vite + React + TypeScript app for capture-first language learning.

## Tech Stack
- React 19
- TypeScript
- Vite
- Tailwind utility classes (via CDN in `index.html`)
- Groq REST API for AI features
- IndexedDB (primary) + localStorage (fallback)

## Project Structure
- `App.tsx`: UI routes, major feature flows, state orchestration
- `i18n.ts`: localization strings and locale resolution
- `services/geminiService.ts`: AI requests and error normalization
- `services/knotStorage.ts`: persistent app state and serialized writes
- `types.ts`: domain types

## Run Locally
1. Install dependencies:
   `npm install`
2. Add `.env.local`:
   `VITE_GROQ_API_KEY=your_key_here`
   `VITE_GROQ_MODEL=llama-3.1-8b-instant` (optional override)
3. Start dev server:
   `npm run dev`
4. Production build:
   `npm run build`

## Localization
Supported app locales:
- `en`
- `zh-CN`
- `zh-TW`
- `system` (resolves using browser/device language)

Add new language by:
1. Extending dictionaries in `i18n.ts`
2. Updating `LanguagePreference` and locale resolver
3. Exposing option in Settings UI

## Storage and Reliability
- App state (`vocab + settings`) is persisted as one snapshot.
- IndexedDB store: `echoknot-db / kv / state`
- Fallback store: localStorage (`echoknot_state`)
- Writes are serialized through a write queue to avoid race conditions.

## AI Behavior
- Auto-fill + echo generation call Groq API.
- Quota errors are detected and mapped to a disabled state.
- UI prevents repeated requests once quota is exhausted.

## Getting Groq Keys
1. Sign in to [console.groq.com](https://console.groq.com/).
2. Open API Keys and create a new key.
3. Copy the key into `.env.local` as `VITE_GROQ_API_KEY`.
4. (Optional) choose a model from your account and set `VITE_GROQ_MODEL`.

## Branding Requirements
The app and docs include:
- “© Tang Spark. Built with love from Norway.”
- Website: `https://tang-spark.no`

## Notes for Future iOS/Android
Current web app already supports `System default` language preference. In native wrappers, map this to OS locale APIs to follow device settings.
