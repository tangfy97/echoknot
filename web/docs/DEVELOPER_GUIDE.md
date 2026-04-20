# Developer Guide (Web)

## Overview
This `web/` workspace contains the browser app for Echoknot.

## Important paths
- `App.tsx`: app shell and route composition
- `i18n.ts`: localization strings
- `services/aiService.ts`: Qwen / DashScope AI client
- `services/knotStorage.ts`: local-first state persistence
- `hooks/useAppController.ts`: feature/state orchestration
- `views/`: screen-level UI
- `components/`: reusable web UI pieces

## Local setup
```bash
npm install
npm run dev
```

Example `web/.env.local`:
```env
QWEN_API_KEY=your_dashscope_key
QWEN_MODEL=qwen3.5-plus
# Optional:
# QWEN_BASE_URL=https://dashscope.aliyuncs.com/compatible-mode/v1
# QWEN_CHAT_COMPLETIONS_URL=https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions
```

## Deployment
For Railway, deploy the `web/` folder as the service root.
