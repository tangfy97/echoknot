# Echoknot Web

Web app for Echoknot. This workspace is the browser counterpart to the native iOS app in [`/ios`](/Users/tang0001/Documents/playgroud/echoknot/ios).

## Stack
- Vite
- React 19
- TypeScript
- Qwen via Alibaba Cloud DashScope / Model Studio
- IndexedDB with localStorage fallback

## Run locally
From the `web/` directory:

```bash
npm install
npm run dev
```

Recommended local env file: `web/.env.local`

```env
QWEN_API_KEY=your_dashscope_key
QWEN_MODEL=qwen3.5-plus

# Optional full endpoint override:
# QWEN_CHAT_COMPLETIONS_URL=https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions

# Optional base URL override. If set, /chat/completions is appended automatically.
# Default server fallback is Singapore international:
# QWEN_BASE_URL=https://dashscope-intl.aliyuncs.com/compatible-mode/v1
# China mainland:
# QWEN_BASE_URL=https://dashscope.aliyuncs.com/compatible-mode/v1
```

If you use Alibaba Cloud regional Model Studio instead of the China endpoint, set:

```env
QWEN_BASE_URL=https://<WorkspaceId>.eu-central-1.maas.aliyuncs.com/compatible-mode/v1
```

The web app now mirrors the iOS Qwen config model:
- `QWEN_API_KEY` or `DASHSCOPE_API_KEY`
- `QWEN_MODEL`
- `QWEN_BASE_URL`
- `QWEN_CHAT_COMPLETIONS_URL`

## Build
```bash
npm run build
```

## Production serve
```bash
PORT=8080 npm run start
```

## Railway
Deploy this workspace, not the repo root.

Recommended Railway service settings:
- Root directory: `web`
- Build command: `npm ci && npm run build`
- Start command: `npm run start`

Required Railway env vars:
```env
QWEN_API_KEY=your_dashscope_key
QWEN_MODEL=qwen3.5-plus
PORT=8080
```

Optional Railway env vars:
```env
QWEN_BASE_URL=https://dashscope.aliyuncs.com/compatible-mode/v1
QWEN_CHAT_COMPLETIONS_URL=https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions
```

Important:
- These env vars are read by the Railway Node server, not the browser bundle.
- Changing them requires a redeploy or service restart.
- The browser now calls same-origin `/api/ai/chat`, and Railway proxies that request to Qwen/DashScope server-side.
