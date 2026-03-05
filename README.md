<div align="center">

# Echoknot
### Capture language as lived moments, not isolated words.

[![Vite](https://img.shields.io/badge/Vite-6.x-646CFF?style=flat-square&logo=vite&logoColor=white)](https://vitejs.dev/)
[![React](https://img.shields.io/badge/React-19.x-149ECA?style=flat-square&logo=react&logoColor=white)](https://react.dev/)
[![TypeScript](https://img.shields.io/badge/TypeScript-5.x-3178C6?style=flat-square&logo=typescript&logoColor=white)](https://www.typescriptlang.org/)
[![Groq](https://img.shields.io/badge/AI-Groq-F55036?style=flat-square)](https://console.groq.com/)

</div>

---

## Why Echoknot
Most vocabulary tools are designed like drills.
**Echoknot** is designed like memory.

You capture words from daily life, tie them to where they happened, and revisit them through short context-rich stories.

It is not a flashcard deck. Not a dictionary. Not a vocabulary ledger.
It is your lived language trail.

## Product highlights
- Capture-first flow for words heard in real life.
- Memory anchors to attach words to real moments.
- Compact knot browser with grouping by date or anchor.
- Echo story generation from selected knots (minimum 3, maximum 8 per generation).
- Free-plan AI guardrails for cost control:
  - Daily auto-fill limit: `20`
  - Daily echo generation limit: `6`
  - Daily limits reset at local midnight.
- First-time walk-through and in-context help hints.
- Multilingual app UI:
  - English
  - 简体中文
  - 繁體中文（台灣）
  - System default mode (ready for future iOS/Android locale flow)

## Design language
- Nordic-inspired visual tone.
- Frosted glassmorphism layers.
- Calm grayscale base with restrained orange accents.
- Soft edges, breathable spacing, readable typography.

## AI model and cost posture
AI features (auto-fill, echo story) run on **Groq**.

- Designed for practical quality, not maximal model size.
- Current default: `llama-3.1-8b-instant`.
- Quota-aware behavior: when limits are hit, AI actions are disabled to avoid repeated failures.
- Free-plan daily limits are enforced in-app for cost protection:
  - `20` auto-fill calls/day
  - `6` echo generation calls/day

## Language docs
- English (this file)
- [简体中文](README.zh-CN.md)
- [繁體中文（台灣）](README.zh-TW.md)

## Developer guides
- [Developer guide (English)](docs/DEVELOPER_GUIDE.md)
- [开发者指南（简体中文）](docs/DEVELOPER_GUIDE.zh-CN.md)
- [開發者指南（繁體中文・台灣）](docs/DEVELOPER_GUIDE.zh-TW.md)

## Quick start
```bash
npm install
```

Create `.env.local`:
```env
VITE_GROQ_API_KEY=your_groq_key
VITE_GROQ_MODEL=llama-3.1-8b-instant
```

Run locally:
```bash
npm run dev
```

Build:
```bash
npm run build
```

## Deploy note (important)
If local works but deployed app says missing `VITE_GROQ_API_KEY`, your CI/build environment is not injecting env vars.

For GitHub Actions, pass secrets during build:
```yaml
- name: Build
  run: npm run build
  env:
    VITE_GROQ_API_KEY: ${{ secrets.VITE_GROQ_API_KEY }}
    VITE_GROQ_MODEL: llama-3.1-8b-instant
```

## Security note
`VITE_*` variables are embedded in frontend bundles.
For stronger production security, route Groq requests through a backend proxy and keep API keys server-side.

---

## Copyright
© Tang Spark. Built with love from Norway.
Website: [tang-spark.no](https://tang-spark.no)
