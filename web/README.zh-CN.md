# Echoknot Web

Web 端代码现已集中在 `web/` 目录。

当前 AI 提供方已从 Groq 切换为 Qwen / Alibaba Cloud DashScope，推荐直接查看英文说明：
- `web/README.md`

常用环境变量：

```env
QWEN_API_KEY=your_dashscope_key
QWEN_MODEL=qwen3.5-plus
# 可选：
# QWEN_BASE_URL=https://dashscope.aliyuncs.com/compatible-mode/v1
# QWEN_CHAT_COMPLETIONS_URL=https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions
```

Railway 部署：
- 将服务根目录设为 `web`
- 构建命令：`npm ci && npm run build`
- 启动命令：`npm run start`
