<div align="center">

# Echoknot
### 把语言学在生活里，而不是背在清单里。

[![Vite](https://img.shields.io/badge/Vite-6.x-646CFF?style=flat-square&logo=vite&logoColor=white)](https://vitejs.dev/)
[![React](https://img.shields.io/badge/React-19.x-149ECA?style=flat-square&logo=react&logoColor=white)](https://react.dev/)
[![TypeScript](https://img.shields.io/badge/TypeScript-5.x-3178C6?style=flat-square&logo=typescript&logoColor=white)](https://www.typescriptlang.org/)
[![Groq](https://img.shields.io/badge/AI-Groq-F55036?style=flat-square)](https://console.groq.com/)

</div>

---

## 为什么是 Echoknot
很多词汇工具都在“刷题”。
**Echoknot** 更像“记录记忆”。

你把生活中听到的词先抓下来，再把它和当下场景绑定，最后通过短故事反复回忆语境。

它不是闪卡，不是词典，也不是单词本。
它是你在另一种语言里的生活轨迹。

## 产品亮点
- 先记录、后扩展：把真实场景中的词先存下来。
- 记忆场景（anchor）：把词和生活瞬间绑定。
- 紧凑浏览：按日期或场景分组查看词结。
- 回声故事：从你选择的词结生成故事（成本可控）。
- 新手引导 + 关键功能提示，学习曲线更平滑。
- 多语言界面：
  - English
  - 简体中文
  - 繁體中文（台灣）
  - 跟随系统（为未来 iOS/Android 系统语言流程准备）

## 设计语言
- 北欧克制美学基调。
- 玻璃拟态（frosted / translucent）层次。
- 浅灰主调 + 低饱和橙色重点。
- 圆角、留白、软阴影、可读性优先。

## AI 模型与成本策略
AI 功能（自动补全、回声故事）基于 **Groq**。

- 以“够用质量 + 更高吞吐”为优先策略。
- 当前默认模型：`llama-3.1-8b-instant`。
- 额度感知：触发限额后会自动禁用 AI 按钮，避免连续失败请求。

## 多语言文档
- [English](README.md)
- 简体中文（本文件）
- [繁體中文（台灣）](README.zh-TW.md)

## 开发者指南
- [Developer guide (English)](docs/DEVELOPER_GUIDE.md)
- [开发者指南（简体中文）](docs/DEVELOPER_GUIDE.zh-CN.md)
- [開發者指南（繁體中文・台灣）](docs/DEVELOPER_GUIDE.zh-TW.md)

## 快速开始
```bash
npm install
```

创建 `.env.local`：
```env
VITE_GROQ_API_KEY=your_groq_key
VITE_GROQ_MODEL=llama-3.1-8b-instant
```

本地运行：
```bash
npm run dev
```

生产构建：
```bash
npm run build
```

## 部署提示（重要）
如果本地可用、线上提示缺少 `VITE_GROQ_API_KEY`，通常是 CI/构建环境没有注入变量。

GitHub Actions 示例：
```yaml
- name: Build
  run: npm run build
  env:
    VITE_GROQ_API_KEY: ${{ secrets.VITE_GROQ_API_KEY }}
    VITE_GROQ_MODEL: llama-3.1-8b-instant
```

## 安全提示
`VITE_*` 变量会进入前端产物。
如果要更高安全性，建议使用后端代理调用 Groq，把 API Key 保留在服务端。

---

## 版权
© Tang Spark。来自挪威，用心打造。
官网：[tang-spark.no](https://tang-spark.no)
