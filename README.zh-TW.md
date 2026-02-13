<div align="center">

# Echoknot
### 把語言學在生活裡，而不是背在清單裡。

[![Vite](https://img.shields.io/badge/Vite-6.x-646CFF?style=flat-square&logo=vite&logoColor=white)](https://vitejs.dev/)
[![React](https://img.shields.io/badge/React-19.x-149ECA?style=flat-square&logo=react&logoColor=white)](https://react.dev/)
[![TypeScript](https://img.shields.io/badge/TypeScript-5.x-3178C6?style=flat-square&logo=typescript&logoColor=white)](https://www.typescriptlang.org/)
[![Groq](https://img.shields.io/badge/AI-Groq-F55036?style=flat-square)](https://console.groq.com/)

</div>

---

## 為什麼是 Echoknot
很多詞彙工具偏向「刷題」。
**Echoknot** 更像「保存記憶」。

你先把生活中聽到的詞記下來，再把它和當下情境綁在一起，最後用短故事反覆喚回語境。

它不是閃卡，不是字典，也不是單字本。
它是你在另一種語言裡的生活軌跡。

## 產品亮點
- 先記錄、後擴展：先存下真實場景中的詞。
- 記憶情境（anchor）：把詞和生活瞬間綁定。
- 緊湊瀏覽：可依日期或情境分組查看詞結。
- 回聲故事：由你選擇的詞結生成故事（成本可控）。
- 新手導覽 + 關鍵功能提示，學習更順。
- 多語系介面：
  - English
  - 简体中文
  - 繁體中文（台灣）
  - 跟隨系統（已為未來 iOS/Android 系統語言流程預備）

## 設計語言
- 北歐克制美學基調。
- 玻璃擬態（frosted / translucent）層次。
- 淺灰主調 + 低飽和橘色重點。
- 圓角、留白、柔和陰影、可讀性優先。

## AI 模型與成本策略
AI 功能（自動補全、回聲故事）使用 **Groq**。

- 優先「夠用品質 + 較高吞吐」。
- 目前預設模型：`llama-3.1-8b-instant`。
- 額度感知：觸發限額後會自動停用 AI 按鈕，避免連續失敗請求。

## 多語系文件
- [English](README.md)
- [简体中文](README.zh-CN.md)
- 繁體中文（台灣）（本文件）

## 開發者指南
- [Developer guide (English)](docs/DEVELOPER_GUIDE.md)
- [开发者指南（简体中文）](docs/DEVELOPER_GUIDE.zh-CN.md)
- [開發者指南（繁體中文・台灣）](docs/DEVELOPER_GUIDE.zh-TW.md)

## 快速開始
```bash
npm install
```

建立 `.env.local`：
```env
VITE_GROQ_API_KEY=your_groq_key
VITE_GROQ_MODEL=llama-3.1-8b-instant
```

本機執行：
```bash
npm run dev
```

正式建置：
```bash
npm run build
```

## 部署提示（重要）
如果本機可用、線上卻顯示缺少 `VITE_GROQ_API_KEY`，通常是 CI/建置環境沒有注入變數。

GitHub Actions 範例：
```yaml
- name: Build
  run: npm run build
  env:
    VITE_GROQ_API_KEY: ${{ secrets.VITE_GROQ_API_KEY }}
    VITE_GROQ_MODEL: llama-3.1-8b-instant
```

## 安全提示
`VITE_*` 變數會被打包進前端產物。
若要更高安全性，建議改用後端代理呼叫 Groq，把 API Key 留在伺服器端。

---

## 版權
© Tang Spark。來自挪威，用心打造。
官網：[tang-spark.no](https://tang-spark.no)
