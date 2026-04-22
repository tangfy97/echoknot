# Echoknot 微信小程序

## 目录
- `miniprogram/`: 小程序前端
- `cloudfunctions/`: CloudBase 云函数
- `../packages/echoknot-core`: 共享业务核心

## 本地开发
1. 在微信开发者工具中打开 `miniapp/`
2. 将 `project.config.json` 中的 `appid` 换成你自己的小程序 AppID
3. 开通并关联 CloudBase 云开发环境
4. 在 `miniprogram/services/config.js` 和 `miniprogram/services/config.ts` 中填入云开发环境 ID
5. 将 `enableCloud` 改为 `true`
6. 如需本地类型检查，在 `miniapp/` 下执行 `npm install`

## 说明
- 当前实现只使用中国本地服务链路：微信小程序 + 腾讯云开发 CloudBase + 腾讯混元
- AI 提示词和同步判定都在云函数端
- 客户端不包含任何服务端密钥
