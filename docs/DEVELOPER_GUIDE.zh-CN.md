# 开发者指南（简体中文）

## 概述
Echoknot 是一个基于 Vite + React + TypeScript 的语言学习应用，核心是“先记录，再复习”。

## 技术栈
- React 19
- TypeScript
- Vite
- Tailwind 工具类（通过 `index.html` CDN）
- Groq REST API（AI 功能）
- IndexedDB（主存储）+ localStorage（兜底）

## 项目结构
- `App.tsx`：路由、主要交互流程、状态编排
- `i18n.ts`：多语言文案与语言解析
- `services/geminiService.ts`：AI 请求与错误归一化
- `services/knotStorage.ts`：应用状态持久化与串行写入
- `types.ts`：领域类型定义

## 本地运行
1. 安装依赖：
   `npm install`
2. 新建 `.env.local`：
   `VITE_GROQ_API_KEY=your_key_here`
   `VITE_GROQ_MODEL=llama-3.1-8b-instant`（可选）
3. 启动开发环境：
   `npm run dev`
4. 生产构建：
   `npm run build`

## 多语言
支持语言：
- `en`
- `zh-CN`
- `zh-TW`
- `system`（跟随浏览器/设备语言）

新增语言步骤：
1. 在 `i18n.ts` 增加字典
2. 更新 `LanguagePreference` 与解析逻辑
3. 在设置页面加入新语言选项

## 存储与可靠性
- 应用状态（`vocab + settings`）按单快照保存
- IndexedDB：`echoknot-db / kv / state`
- localStorage 兜底：`echoknot_state`
- 通过写入队列串行落盘，减少并发写入冲突

## AI 行为
- 自动补全与回声故事调用 Groq API
- 额度错误会被识别并映射为禁用状态
- 额度耗尽后界面会阻止重复请求

## 如何获取 Groq Key
1. 登录 [console.groq.com](https://console.groq.com/)。
2. 打开 API Keys，创建新 key。
3. 复制到 `.env.local` 的 `VITE_GROQ_API_KEY`。
4. （可选）选择可用模型并设置 `VITE_GROQ_MODEL`。

## 品牌信息要求
应用与文档统一包含：
- “© Tang Spark。来自挪威，用心打造。”
- 官网：`https://tang-spark.no`

## 面向未来 iOS/Android
当前 Web 端已支持“跟随系统”语言模式。未来接入原生壳时，可直接映射系统语言 API。
