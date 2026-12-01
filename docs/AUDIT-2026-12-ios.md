# Echoknot iOS + 后端 全面审计（2026-12-01）

范围：`ios/Echoknot`（SwiftUI 应用）、生产 AI 代理 `tang-spark.no/netlify/functions/echoknot-ai-chat.mjs`、Firebase（Auth / Firestore / `firestore.rules`）、StoreKit 订阅。
不在范围：`web/`、`miniapp/`、`packages/echoknot-core`（按要求不管）。

方法：逐文件读源码，对照 `screenshots/raw/` 的 6 张实机截图，用 `better-interface` 及其 7 个领域 skill（accessibility / layout / writing / typography / colors / ui / motion）审 UI，用 senior-architect / backend / security 的视角审架构与后端。颜色对比度为按 token 实算，不是估计。

**结论：Block。** 有 4 类必须在重构前或重构第一阶段解决的问题：AI 代理是公开中转、云同步会清空备份、上架合规缺项、系统级无障碍失效。下面每条都带文件和行号。

---

## 0. 一页总览（按优先级）

| # | 级别 | 问题 | 位置 |
|---|---|---|---|
| 1 | P0 安全/成本 | AI 代理无鉴权、无限流、接收任意 prompt，是一个用你 Qwen key 的公开 LLM 中转 | `tang-spark.no/netlify/functions/echoknot-ai-chat.mjs:79` |
| 2 | P0 成本 | 每日 AI 额度只在客户端计数（存于 `AppSettings`，可被重装/改时间/直接调接口绕过）；每次 `addWord` 还会额外发一次不计额度的后台 AI 调用 | `Models/AppSettings.swift:498`、`Controllers/AppController.swift:434` |
| 3 | P0 数据丢失 | 重装后走完引导再登录同步，本地“几乎空”的状态会覆盖云端完整备份 | `Services/FirestoreSyncService.swift:195` |
| 4 | P0 数据上限 | 整个词库存在 Firestore 单个文档里（1 MiB 上限），规则却允许 5000 词；带 AI 扩展的词条约 1–2 KB，几百到一千词就会写入失败 | `FirestoreSyncService.swift:82`、`firestore.rules:33` |
| 5 | P0 上架 | 支持 Sign in with Apple 但无应用内删除账户（Guideline 5.1.1(v)） | 全仓无 `user.delete` |
| 6 | P0 上架 | 订阅购买处无自动续费说明、周期、条款/隐私链接（3.1.2） | `Views/Screens/SettingsView.swift:440` |
| 7 | P0 上架 | 缺 `PrivacyInfo.xcprivacy`（使用 UserDefaults 属于 required-reason API） | `ios/Echoknot/` |
| 8 | P0 上架/隐私 | 用户内容在任何同意之前就发给第三方 AI（每次启动拉“每日名言”，添加单词即调用）；同意页只在登录前出现（5.1.2(i)） | `AppController.swift:110`、`SettingsView.swift:86` |
| 9 | P0 无障碍 | 根视图用固定值覆盖系统动态字体；另有 72 处 `.font(.system(size:))` 完全不缩放 | `Views/Common/RootContainerView.swift:72` |
| 10 | P1 数据 | 同步期间的本地修改会被同步结果覆盖（`applyLoadedState` 整体替换） | `AppController.swift:194` |
| 11 | P1 数据 | “刷新单词”会用 AI 结果覆盖用户手写的释义和例句 | `AppController.swift:650` |
| 12 | P1 架构 | `AppController` 1230 行上帝对象（状态、同步、订阅、额度、PDF 渲染、荷兰语冠词修正）；View 直接调 `AIService` 绕过 DI | `AppController.swift`、`AddWordView.swift:401`、`EchoView.swift:1093` |

---

## 1. 后端与安全

### 1.1 AI 代理是公开中转（P0）

`echoknot-ai-chat.mjs` 的完整逻辑：收到 POST → 取 `prompt` 字符串（≤12000 字）→ 加上你的 `QWEN_API_KEY` 转发给 DashScope → 原样返回。

- 没有任何调用方身份：无 App Check / App Attest、无用户 token、无签名。
- 没有限流、没有每日成本上限、没有按用户计数。
- prompt 完全由客户端拼装，所以任何人抓一次包就能拿它做任意用途（写作业、跑脚本、批量生成），费用记在你账上。
- 上游错误原样回传（`upstream.status` + 上游 JSON），会泄露供应商、模型和配额信息。
- `temperature`、`jsonMode` 由客户端控制。

**重构方向**：后端只暴露**业务动作**，不暴露 prompt。

```
POST /v1/knots:enrich     { word, language, learnerLocale, level }  → EnrichResult (JSON schema)
POST /v1/echoes:generate  { knotIds | words[≤8], language, level, sentences } → EchoResult
```

- prompt 模板、模型、温度、输出 schema 全部在服务端。
- 每个请求必须带 **Firebase App Check（App Attest provider）** token + **Firebase Auth ID token**（匿名登录即可，不影响“无需注册”的体验）。
- 额度在服务端按 `uid` + 自然日计数（Firestore 事务或 Redis），Premium 身份由服务端通过 **App Store Server API** 校验交易得出，不信任客户端声明。
- 全局日成本熔断（超过阈值直接 503）、单请求输入长度限制、按 IP 的兜底限流。
- 错误统一成 `{code: "quota_exceeded" | "invalid_input" | "unavailable", retryAfter?}`，客户端不再靠字符串里有没有 “429” 判断（`Services/AIService.swift:430`）。

**平台建议**：你已经在用 Firebase，直接用 **Cloud Functions for Firebase (v2) + App Check + Anonymous Auth + Firestore 计数**，一个供应商解决鉴权、额度、同步；退役 Netlify 函数。

### 1.2 额度体系（P0）

- `dailyAutoFillCount` / `dailyEchoCount` 存在本地设置里，并随整份状态同步到云端（`firestore.rules` 允许客户端任意写 `settings` map）。改设备时间、重装、或直接调接口都能绕过。
- `addWord` 成功后会再发一次 `expandWord`，注释明确写了“后台扩展不扣额度”（`AppController.swift:373`）。也就是每添加一个词至少一次免费 AI 调用；如果先点了闪电自动补全，就是两次。
- `refreshWordBook` 顺序刷新整个词库，一次点击可以把当日额度全部用完（`AppController.swift:510`）。
- 每日名言每次冷启动（缓存失效时）都调一次 AI，不计额度（`AppController.swift:113`）。

**重构方向**：三个 AI 操作（`autoFillWord` / `expandWord` / `refreshWordDetails`，`AIService.swift:596/631/651`）的输出高度重叠，合并成一个 `enrich`，保存单词时只调一次。每日名言改为本地精选列表（也规避 AI 编造名人名言的问题）。

### 1.3 Firestore 数据模型（P0）

现状：`users/{uid}/settings/profile` 一个文档装下 `{vocab[], settings, recentEchos[], favoriteEchos[]}`。

- **1 MiB 文档上限**：不可扩展，用户越活跃越先坏。
- **整份覆盖写**：每次任何改动（包括改主题、额度计数 +1）都上传整个词库（`AppController.swift:1112`，500ms 防抖）。
- **整份 LWW + 设备时钟**：冲突按 `lastMutationAtMs` 比较，依赖设备时钟。
- `upsertProfile` 每次登录都把 `createdAtMs` 改成当前时间（`FirestoreSyncService.swift:90`）。
- 规则只校验了顶层形状，`vocab` 内部每个元素的字段和大小完全不校验。

**重构方向**：

```
users/{uid}                        { createdAt, plan, ... }        // 服务端写 plan
users/{uid}/knots/{knotId}         { word, language(BCP-47), translation, ..., updatedAt, deletedAt? }
users/{uid}/echoes/{echoId}        { ..., favorite, updatedAt, deletedAt? }
users/{uid}/prefs/main             { learnerLanguage, level, ... }  // 只放真正需要跨设备的偏好
quota/{uid}_{yyyymmdd}             // 仅服务端可写
```

- 按记录同步，`updatedAt` 用 `FieldValue.serverTimestamp()`，删除写墓碑（`deletedAt`），按记录 LWW。
- 增量拉取：`where updatedAt > lastPulledAt`。
- 规则按字段校验类型与长度；`quota`、`plan` 客户端只读。

### 1.4 同步会清空云端备份（P0，可复现推理）

`FirestoreSyncService.swift:183-199`：

1. 用户换手机/重装 → 走完引导（`onboardingSeen = true`、`targetLanguage` 被改）。
2. `hasMeaningfulCloudContent` 因为 settings 与默认值不同而为 `true`（`:149`）。
3. 新安装的 `lastCloudSyncAtMs == 0` → `shouldPreferLocalState` 直接返回 `true`（`:195`）。
4. `synchronize` 走 `upload(localCandidate)`，`setData(merge: true)` 会把 `state` 字段整体替换成本地的空词库。

结果：用户为了恢复备份而登录，反而把备份清空。同样，`syncNow` 期间用户新增的词，会在同步结果返回时被 `applyLoadedState` 整份覆盖掉（`AppController.swift:194`）。

按记录同步（1.3）后这两类问题会一起消失；在那之前，最低限度要在“本地无词条”时永远先拉取云端。

### 1.5 本地存储（P1）

`Services/AppStorage.swift`

- 每次改动写三份完整快照：主文件、备份文件拷贝、UserDefaults（`:88-100`）。UserDefaults 不适合存 MB 级数据（启动时整份载入内存）。
- Keychain 不可用时静默回退为**明文**写入（`:252`），与 README 中“静态加密”的说法不符。
- 单个 JSON blob，任何字段修改都是 O(N) 编码 + AES-GCM + 写盘。

**重构方向**：SQLite（建议 GRDB，或 SwiftData）按记录存储，iOS Data Protection（`NSFileProtectionCompleteUntilFirstUserAuthentication`）代替自管 AES key；去掉 UserDefaults 快照与“warm start”双轨加载。

### 1.6 其他

- `GoogleService-Info.plist` 已提交：Firebase 客户端 key 本身不是秘密，但在没有 App Check 时等于公开了 Firestore/Auth 入口，与 1.1 一起修。
- 仓库里以 gitlink 形式提交了 `ios/.claude/worktrees/recursing-easley`、`tender-babbage` 两个工作树，应移除。
- 没有 CI；39 个 XCTest 用例集中在 Controller/Storage，同步冲突逻辑没有测试。

---

## 2. iOS 架构

| 问题 | 证据 | 建议 |
|---|---|---|
| 上帝对象 | `AppController.swift` 1230 行，含 PDF 渲染（`:834`）、荷兰语冠词修正（`:458`）、订阅、同步、额度、连续打卡 | 拆为 `KnotStore`（仓储）、`SyncEngine`、`EntitlementStore`、`AIGateway`、`ExportService`；视图通过 `@Environment` 注入 |
| 自造导航 | `RootContainerView.swift:96` 用 ZStack + `opacity/frame(0)` 模拟 Tab，Add 是覆盖层，没有 `NavigationStack` | 原生 `TabView`（iOS 18 `Tab` API，iOS 26 自动获得 Liquid Glass 标签栏）+ 每个 Tab 一个 `NavigationStack`；Capture 用 sheet |
| 巨型视图 | `EchoView` 1648 行、`KnotDictionaryView` 1428、`SettingsView` 1188（接收 30+ 个闭包参数，`RootContainerView.swift:147`） | 每屏拆成子视图 + 一个 `@Observable` 屏幕模型 |
| 绕过依赖注入 | `AddWordView.swift:401`、`EchoView.swift:1093` 直接调 `AIService` 静态方法 | 统一经由注入的 `AIGateway` 协议 |
| 字符串类型的语言 | `language: String` 存 `"Dutch"`，散落 `if language == "Dutch"`（`WordEntry.swift:300`、`AppController.swift:471`） | `LearningLanguage` 枚举，持久化为 BCP-47（`nl`、`sv`、`zh-Hans`） |
| 数据模型重复 | `grammar` 与 `aiExpansion.grammar`、`sampleUsage` 与 `aiExpansion.exampleSentence` 并存，靠 `effectiveGrammar` 兜底 | 一个 `Knot` 结构：用户字段 + `enrichment`（带来源/时间），不再双份 |
| 设置里混了运行时状态 | `AppSettings` 同时存偏好、UI 计数（`recentKnotsVisibleCount`）、额度、打卡、同步时间戳，并整体上云 | 偏好 / 本地 UI 状态 / 服务端额度 三处分开 |
| 故事解析靠正则 | AI 返回纯文本，靠匹配 “Translation:/翻译” 标题切分（`UIHelpers.swift:44`）；模型字段名却叫 `englishStory`，导出时又硬写 “English:”（`EchoStory.swift:14`） | 服务端返回 JSON：`{story, translation, usedWords[]}` |
| 自定义 i18n | `Helpers/I18n.swift` 1189 行 Swift 字典，无复数规则、无翻译工具链 | Xcode String Catalog（`.xcstrings`） |
| 配置分支残留 | `AIService.swift:251` 的 provider 解析无论什么值都返回 `.qwen`；`PremiumEntitlementService` 保留永远返回 `false` 的邀请码路径 | 删除 |

---

## 3. 用户流程

### 3.1 首次启动

现状：6 步文字引导（`WalkthroughOverlayView.swift:47`）——选语言、选等级、然后 4 页功能说明，其中包括额度数字和“Wordbook now has Explore, Search, and All modes”这种更新日志式文案（`I18n.swift:42`）。同时后台已在拉 AI 每日名言。

问题：到第一个有价值的动作（记下一个词）之前要读 4 页说明；说明的是界面位置而不是价值；额度数字写死在文案里，改额度就要改三种语言的文案。

**目标流程**：选学习语言（1 屏）→ AI 使用说明与同意（1 屏，满足 5.1.2(i)）→ 直接进入 Capture，键盘弹起。等级默认 B1，在第一次生成故事时再问或在设置里改。

### 3.2 Capture（核心动作）

现状（截图 02）：
- 词输入框的提示语就是标签（“What did you hear in Dutch?”）。
- 自动补全的闪电按钮只在输入后出现；空状态下输入框旁最显眼的按钮是**额度统计图标**（`chart.bar`，`AddWordView.swift:114`），截图里看起来像柱状图，和“点击闪电”的占位文案对不上。
- 释义框占位文字是“Auto-fills after clicking the bolt”——用占位文字解释操作。
- 加载时图标变成 `bolt.slash.fill`，含义是“禁用”而不是“进行中”。
- Capture 是底部 Tab，但页面左上有返回按钮，导航模型自相矛盾。

**目标流程**：输入单词 → 回车/保存即落库 → 服务端 `enrich` 一次 → 卡片就地填充，可编辑。没有单独的闪电按钮，也没有“先补全再保存”的两段式。离线或额度用尽时照样保存，补全排队。

### 3.3 Wordbook

现状（截图 03）：在看到第一个词之前有 3 个顶部图标（其中 “A” 是批量改首字母小写，刷新是“用 AI 刷新整个词库”）、语言 chips、搜索框、Explore/Search/All 分段、日期/词性/字母三个下拉、再加一行带说明文字的 “Recent” 小节头。

问题：搜索框和 “Search” 模式重复；两个批量破坏性操作以无标签图标的形式放在最显眼的位置；“刷新整个词库”会用光额度并覆盖用户手写内容（见 0 #11）。

**目标**：`List` + `.searchable` + 一个筛选菜单（语言 / 词性 / 时间）；字母索引用原生 section index。批量操作移到 “…” 菜单并加确认。

### 3.4 Echo

现状（截图 04）：标题下说明 “Max 8 words per story to control cost”（把成本暴露给用户）；列表行没有可见的选中控件；生成按钮在列表下方，被浮动导航遮住；可以选 8 个以上，生成时被 `prefix(8)` 静默截断（`EchoView.swift:1091`）；失败时把错误文案当成一篇“故事”显示（`EchoView.swift:1117`）。

**目标**：打开即给出一组推荐词（最近或待复习），一键生成；“换词”是次要操作；选择上限在 UI 上强制，并用计数显示；生成按钮固定在底部安全区；失败显示错误状态和重试。

### 3.5 Premium 与设置

现状（截图 06）：设置页第一张卡就是付费墙；价值点和 AI 用量卡里的说明重复两次；“30 -> 200/day” 用 ASCII 箭头（`I18n.swift:357`）；购买按钮旁缺订阅法律信息。

**目标**：用 StoreKit `SubscriptionStoreView`（自动包含价格、周期、续费说明、条款/隐私链接）作为独立 paywall sheet，在额度用尽或点“云备份”时出现；设置页回到原生 `Form`，账户区提供“删除账户”（删除 Firebase 用户 + 云端数据 + 撤销 Apple token）。

### 3.6 产品层面的缺口（需要你决定）

- **没有复习闭环**：记下的词之后，只有“今日一词”和手动选词生成故事。除了连续打卡，没有机制把用户拉回来复习。建议加一个轻量间隔重复（只记 “到期日”），驱动 Today 和 Echo 的默认选词。
- **只能导出不能导入**：免费用户唯一的备份是导出 JSON，但没有导入入口，所以导出的文件无法用来恢复。

---

## 4. UI 审计（better-interface）

**范围**：iOS 应用全部 5 个主屏 + 单词详情 sheet + 引导 + 底部导航，浅色模式（截图）与源码。技术栈：SwiftUI，iOS 17+，自定义 `AppTheme` token（`Helpers/AppTheme.swift`），Plus Jakarta Sans + 系统 serif。项目内的界面约定文档：无（README 中有零散设计说明）。

| 领域 | 检查依据 | 结果 |
|---|---|---|
| Accessibility | `RootContainerView`、`AppNavigationBar`、`AddWordView` 按钮、`accessibilityLabel` 计数（13 处 / 68 个 SF Symbol） | 3 |
| Layout | 截图 01–06，导航遮挡，Wordbook 控件密度 | 3 |
| Writing | `I18n.swift` en 部分、截图文案 | 2 |
| Typography | 72 处 `.font(.system(size:))`、导航 9.5pt、日期格式 | 2 |
| Colors | `AppTheme.swift` token，实算对比度 | 2 |
| UI | 关闭控件、图标语义 | 1 |
| Motion | `SpringyButtonStyle` 用法，`shimmer` | 1 |

| 严重度 | 领域 | 位置 | 现状 | 修改 | 原因 |
|---|---|---|---|---|---|
| HIGH | Accessibility | `Views/Common/RootContainerView.swift:72` | `.dynamicTypeSize(controller.settings.fontScale.dynamicTypeSize)` 固定为 `.large/.xLarge/.xxLarge` | 删除这行和 App 内“字体大小”设置，跟随系统动态字体；需要限制时用 `.dynamicTypeSize(...DynamicTypeSize.accessibility3)` 范围 | 系统辅助功能大字被 App 设置覆盖（WCAG 1.4.4） |
| HIGH | Typography | 72 处，如 `AddWordView.swift:95`、`AppNavigationBar.swift:148`、`KnotDetailSheet.swift:565` | `.font(.system(size: 15, weight: .semibold))` | 改用文本样式 `.font(.subheadline.weight(.semibold))`，或 `AppTheme.jakartaSans(_:size:relativeTo:)` | 固定字号不随动态字体缩放（1.4.4） |
| HIGH | Accessibility | `Views/Screens/AddWordView.swift:111` | `chart.bar` 图标按钮，无 `accessibilityLabel` | 删除此按钮（额度在设置可见）；若保留，加 `.accessibilityLabel("AI usage")` | 交互控件无可访问名称 |
| HIGH | Colors | `SettingsView.swift:455`（及 `:353 :373 :498 :758 :790`） | `AppTheme.onAccent` 文字在 `AppTheme.orange` 填充上，浅色 **2.85:1** | 主按钮填充改用 `orangeStrong`（与 `onAccent` 对比远高于 4.5:1），或把 `orange` 浅色压暗到 L≈0.45 | 17pt semibold 属大号文字，阈值 3:1 仍不达标 |
| HIGH | Accessibility | `Views/Common/AppNavigationBar.swift:148`、`:192` | 未选中标签 9.5pt（可再缩到 0.68 倍），`textSecondary.opacity(0.70)` 实测 **3.10:1**；选中态借用名词蓝 **4.08:1** | 换原生 `TabView`；若保留自定义，标签用 `.caption2` 并去掉透明度 | 小号文字低于 4.5:1 |
| HIGH | Layout | 截图 01、04、06；`RootContainerView.swift:75` | 浮动导航覆盖内容：今日名言、Echo 的生成按钮、设置项被压在导航下 | 原生 `TabView` 自动处理安全区；自定义时给每个 ScrollView `.safeAreaInset(edge: .bottom)` 等于导航高度 | 主要操作被遮挡，需要猜测滚动 |
| HIGH | Writing | `EchoView.swift:1117`、`AIService.swift:415` | 失败时显示为“故事”；网络错误为 “Network request blocked (-1009)… Check … blockers” | 显示错误状态：“无法生成故事。检查网络后重试。”+ 重试按钮 | 错误没有给出可执行的恢复方式 |
| MEDIUM | Colors | `AppNavigationBar.swift:25` | `navAccent = AppTheme.posColor(for: .noun)`；`AccentColor` 资源是橙色 `#EF7829`，与陶土色主题都不一致 | 导航和系统 tint 统一为一个 accent token；词性色只用于词性 | 一种颜色只表达一种含义 |
| MEDIUM | Layout | `KnotDictionaryView`（截图 03） | 内容前有 9 组控件；搜索框与 “Search” 模式重复 | `.searchable` + 一个筛选菜单；去掉 Explore/Search/All | 主内容被推到首屏之外 |
| MEDIUM | Writing | `I18n.swift:46`、`:196`，以及各屏 `subtitle` | “A quiet focus for your next review.”、“Max 8 words per story to control cost.” | 删除副标题；上限用选择计数 “3/8” 表达 | 布局已能表达的内容不需要说明文字，成本是内部考量 |
| MEDIUM | Typography | `KnotDetailSheet`（截图 05） | 日期 “10/05/2026” | `Date.FormatStyle`（`.dateTime.day().month(.abbreviated).year()`）按语言区域格式化 | DD/MM 与 MM/DD 歧义 |
| MEDIUM | Layout | `KnotDetailSheet`（截图 05） | 头部同时有拖拽条和 × 关闭；“de noun”重复了冠词与 Noun 标签；“More details / Tags” 为只装标签的二级入口 | 去掉 ×（或拖拽条二选一）；去掉 headlineInfo 重复；标签直接内联 | 重复信息与多余层级 |
| MEDIUM | UI | `AddWordView.swift:93` | 加载中显示 `bolt.slash.fill` | 显示 `ProgressView()` | slash 在 SF Symbols 中表示“关闭/不可用” |
| LOW | Writing | `I18n.swift:357/737/1117` | `"{{free}} -> {{premium}}/day"` | 用 “→” 或直接写成 “每天 200 次” | 键盘替代字符 |
| LOW | Motion | `SpringyButtonStyle` 调用处：0.94 / 0.96 / 0.97 / 0.98 / 0.99 | 同一种按下反馈有 5 个缩放值 | 统一为 0.96，删除参数 | 同一细节两种以上做法 |

**未验证**：VoiceOver 实机走查、深色模式截图、iPad 布局、320pt 宽度与最大辅助字号下的实际渲染（本次未运行模拟器）。对比度为按 token 计算，玻璃材质上的实际渲染值未测。

**结论：Block**（7 项 HIGH）。

---

## 5. 目标架构

```
iOS App (SwiftUI, iOS 17+)
├─ Features/  Today · Capture · Wordbook · Echo · Settings   （每个: View + @Observable Model）
├─ Domain/    Knot · Echo · LearningLanguage(BCP-47) · Level
├─ Data/
│   ├─ KnotRepository        SQLite (GRDB)  ← 唯一真相源，按记录
│   ├─ SyncEngine            增量 push/pull，墓碑，serverTimestamp
│   ├─ AIGateway             调用 /v1/knots:enrich、/v1/echoes:generate
│   └─ EntitlementStore      StoreKit 2 + 服务端校验结果
└─ UI/        String Catalog · AppTheme(语义 token) · 原生 TabView/NavigationStack/Form

Firebase
├─ Auth          匿名（默认）→ 可升级为 Apple 账户（linkWithCredential，数据不丢）
├─ App Check     App Attest
├─ Functions v2  enrich · generateEcho · deleteAccount · verifyTransaction
│                服务端 prompt + JSON schema 输出 + 每日额度 + 成本熔断
└─ Firestore     users/{uid}/knots/* · echoes/* · prefs/main · quota/*（仅服务端写）
```

关键取舍：
- **匿名 Auth 对所有用户默认开启**：额度需要稳定身份。用户无感，仍然“无需注册”；Premium 时把匿名账户关联到 Apple，本地数据和额度都保留。
- **云同步保持 Premium 专属**也可以，但数据结构从第一天就按记录设计。

---

## 6. 分阶段计划

**阶段 0：止血（1–2 天，在当前代码上）**
1. AI 代理加 App Check 校验和按 IP 限流、日成本熔断；Qwen 控制台设置额度告警。
2. `synchronize`：本地无词条时永远拉取云端，不上传。
3. 去掉 `addWord` 后的后台 `expandWord`，去掉 AI 每日名言。
4. 加 `PrivacyInfo.xcprivacy`。

**阶段 1：后端 v1（约 1 周）**
Functions：`enrich`、`generateEcho`（服务端 prompt、schema、额度）、`deleteAccount`、`verifyTransaction`；Firestore 新集合与规则；退役 Netlify 函数。

**阶段 2：数据层（约 1 周）**
`Knot` 新模型 + BCP-47 迁移；GRDB 仓储；旧 `state.json` 一次性迁移；按记录 `SyncEngine` 与冲突测试；JSON 导入。

**阶段 3：UI 与流程（约 2 周）**
原生 `TabView` + `NavigationStack`；按第 3 节重做 Capture / Wordbook / Echo / Settings；String Catalog；动态字体；`SubscriptionStoreView` paywall；删除账户入口；AI 同意屏。

**阶段 4：上架前**
VoiceOver 和最大字号走查、深色模式、iPad；CI（xcodebuild test）；App Review Notes 更新。

---

## 附：本次未覆盖

- `web/`、`miniapp/`、`packages/echoknot-core`：按要求不审。注意 `web/server.mjs` 若仍部署在 Railway 且配置了 key，它和 Netlify 函数一样是开放中转。
- Netlify / Firebase 控制台配置（环境变量、已开启的服务、计费告警）只能从代码推断。

---

## 阶段 0 进度（2026-12-01）

已改代码（未提交，未部署）：

| 项 | 改动 | 位置 |
|---|---|---|
| AI 代理 | 每 IP 每分钟 20 次（Netlify 代码级限流，超限转到 `echoknot-ai-busy` 返回 503）；全站每日调用上限（Netlify Blobs 计数，默认 5000，`ECHOKNOT_AI_DAILY_LIMIT`）；App Check 校验（`ECHOKNOT_APPCHECK_MODE` = `off` / `monitor`（默认）/ `enforce`）；上游错误不再原样回传；只返回 `choices[0].message.content` | `tang-spark.no` 分支 `echoknot/ai-proxy-hardening` |
| 兼容旧版本 | 所有“稍后再试”的响应都不含 `429` / `rate limit` / `quota`，旧版 App 不会因此永久暂停 AI | `netlify/echoknot/proxy-core.mjs` |
| 同步 | 从未同步过的设备：本地没有词条就恢复云端；有词条就按 id 合并后上传，不再覆盖 | `FirestoreSyncService.swift` |
| AI 暂停 | `aiQuotaExceeded` 每天零点自动解除（原来免费用户一旦触发就永久关闭 AI） | `AppController.refreshDailyAIQuotaIfNeeded` |
| 隐藏 AI 调用 | 删掉 `addWord` 后的后台 `expandWord`；自动补全结果直接随单词保存；删掉 AI 每日名言 | `AppController.swift`、`AddWordView.swift`、`DashboardView.swift` |
| App Check | 设备上用 App Attest，Debug/模拟器用 debug provider；代理请求带 `X-Firebase-AppCheck` | `EchoknotIOSApp.swift`、`AIService.swift` |
| 隐私清单 | `PrivacyInfo.xcprivacy`（UserDefaults CA92.1；用户内容、邮箱、用户 ID，仅用于 App 功能） | `ios/Echoknot/` |

需要你在控制台做的事（按顺序）：

1. **Firebase 控制台 → App Check**：给 iOS app 注册 App Attest provider。
2. 跑一次 Debug 版，把 Xcode 控制台打印的 App Check debug token 加到 “Manage debug tokens”。
3. **Netlify**：合并 `echoknot/ai-proxy-hardening` 并部署（会自动 `npm install @netlify/blobs`）。保持 `ECHOKNOT_APPCHECK_MODE` 不设（= monitor）。
4. 发布新版 App。在 Netlify 函数日志里看 `appcheck_rejected` 的比例，等旧版本用户基本升级后，把 `ECHOKNOT_APPCHECK_MODE` 设为 `enforce`。
5. 按实际用量调整 `ECHOKNOT_AI_DAILY_LIMIT`。

仍未处理（属于后续阶段）：删除账户、订阅说明、AI 同意屏、同步期间本地修改被覆盖、按记录同步。

---

## 阶段 1 进度（2026-12-01，已上线后端）

后端仍放在 Netlify（Firebase 是 Spark 免费方案，Cloud Functions 需要 Blaze），与原计划不同。

| 项 | 改动 | 位置 |
|---|---|---|
| API v1 | `POST /echoknot/api/v1/enrich`、`POST …/echo`、`GET …/quota`；App 只发结构化输入，prompt、语言/等级白名单和输出清洗都在服务端 | `tang-spark.no/netlify/echoknot/api-v1.mjs`、`prompts.mjs` |
| 身份 | 每台设备静默匿名登录 Firebase；服务端用 Google 公钥验证 ID token；Sign in with Apple 链接到匿名用户上 | `identity.mjs`、`FirebaseAuthService.swift` |
| 额度 | 按用户、按本地日在 Netlify Blobs 计数（免费 30/10，Premium 200/30），AI 失败自动退还；App 只显示服务端数字 | `quota.mjs`、`AppController.aiQuota` |
| Premium | App 发送 StoreKit 2 签名交易，服务端用 Apple Root CA G3 离线验证 | `entitlement.mjs`、`PremiumEntitlementService.currentEntitlementJWS()` |
| 删除账户 | 设置里新增“删除账户”：Apple 重新确认 → 删除云端备份 → 撤销 Apple token → 删除 Firebase 用户；本机词结保留 | `FirebaseAuthService.deleteAccount`、`SettingsView` |
| 客户端清理 | 删除 `AIService` / `AIClient`（约 700 行客户端 prompt）、本地额度计数和 AI 暂停标记；Echo 故事改为结构化 `{story, translation}` | `EchoknotAPI.swift` |
| 旧接口 | `/echoknot/api/ai/chat` 保留给 1.3 及更早版本，与 v1 共用 App Check、全站上限和 Qwen 调用 | `proxy-core.mjs`、`shared.mjs` |

已知缺口：
- 订阅到期后 App 会自动退出 Apple 账户，此时用户无法在 App 内删除账户（入口只在已登录状态显示）。第 3 阶段重做设置页时把删除入口改为不依赖 Premium。
- Netlify 免费方案每个项目最多 2 条代码级限流规则，现已用满（旧接口 1 条、v1 1 条）。
