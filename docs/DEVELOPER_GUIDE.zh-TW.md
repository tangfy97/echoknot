# 開發者指南（繁體中文・台灣）

## 概述
Echoknot 是一個基於 Vite + React + TypeScript 的語言學習 app，核心是「先記錄，再複習」。

## 技術棧
- React 19
- TypeScript
- Vite
- Tailwind 工具類（透過 `index.html` CDN）
- Groq REST API（AI 功能）
- IndexedDB（主儲存）+ localStorage（備援）

## 專案結構
- `App.tsx`：路由、主要互動流程、狀態編排
- `i18n.ts`：多語系文案與語言解析
- `services/geminiService.ts`：AI 請求與錯誤正規化
- `services/knotStorage.ts`：應用狀態持久化與串行寫入
- `types.ts`：領域型別定義

## 本機執行
1. 安裝相依套件：
   `npm install`
2. 建立 `.env.local`：
   `VITE_GROQ_API_KEY=your_key_here`
   `VITE_GROQ_MODEL=llama-3.1-8b-instant`（可選）
3. 啟動開發環境：
   `npm run dev`
4. 正式建置：
   `npm run build`

## 多語系
支援語言：
- `en`
- `zh-CN`
- `zh-TW`
- `system`（跟隨瀏覽器/裝置語言）

新增語言步驟：
1. 在 `i18n.ts` 新增字典
2. 更新 `LanguagePreference` 與解析邏輯
3. 在設定頁加入語言選項

## 儲存與可靠性
- 應用狀態（`vocab + settings`）以單一快照儲存
- IndexedDB：`echoknot-db / kv / state`
- localStorage 備援：`echoknot_state`
- 透過寫入佇列串行落盤，降低併發寫入衝突

## AI 行為
- 自動補全與回聲故事呼叫 Groq API
- 額度錯誤會被識別並映射為停用狀態
- 額度耗盡後，介面會阻止重複請求

## 如何取得 Groq Key
1. 登入 [console.groq.com](https://console.groq.com/)。
2. 開啟 API Keys，建立新 key。
3. 複製到 `.env.local` 的 `VITE_GROQ_API_KEY`。
4. （可選）選擇可用模型並設定 `VITE_GROQ_MODEL`。

## 品牌資訊要求
App 與文件統一包含：
- 「© Tang Spark。來自挪威，用心打造。」
- 官網：`https://tang-spark.no`

## 面向未來 iOS/Android
目前 Web 版已支援「跟隨系統」語言模式。未來接入原生殼時，可直接映射系統語言 API。
