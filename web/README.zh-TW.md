# Echoknot Web

Web 端程式碼現在集中在 `web/` 目錄。

目前 AI 提供方已從 Groq 切換為 Qwen / Alibaba Cloud DashScope，建議直接查看英文說明：
- `web/README.md`

常用環境變數：

```env
QWEN_API_KEY=your_dashscope_key
QWEN_MODEL=qwen3.5-plus
# 可選：
# QWEN_BASE_URL=https://dashscope.aliyuncs.com/compatible-mode/v1
# QWEN_CHAT_COMPLETIONS_URL=https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions
```

Railway 部署：
- 將服務根目錄設為 `web`
- 建置指令：`npm ci && npm run build`
- 啟動指令：`npm run start`
