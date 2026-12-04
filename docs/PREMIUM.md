# Echoknot Premium 设计与计划

状态：2026-12-02 owner 决定全部要做，用 Apple 自己的订阅（StoreKit `SubscriptionStoreView`），年订阅带免费试用。
2.1 已实现（见 CHANGELOG），2.2 起按第 8 节继续。

## 1. 现状与问题

现在 Premium = 云备份（需 Apple 登录）+ 更高的 AI 日额度（填词 30→200，故事 10→30）。

- **额度差几乎感受不到。** 一天存 30 个词、写 10 个故事的人极少，免费用户基本不会碰到上限，所以"更多 AI"卖不动。
- **备份是唯一真价值**，但要买完再去 Settings 单独登录，购买和开启之间断了一步。
- **入口只有 Settings 一行。** 额度用完的提示（"More tomorrow"）不提 Premium，用户不知道可以买。
- **只有月订阅。** 语言学习类应用的收入主要来自年订阅 + 试用。
- **没在真实 App Store 上验证过购买和恢复购买**（KNOWN_ISSUES）。

## 2. 原则

1. **免费版是完整的闭环**：存词 → AI 填基础释义 → 词结书 → 每天一个故事 → 导出。不锁核心动作，不锁用户自己的内容。
2. **Premium 卖"更深、能听、不丢"**，不卖"更多次数"。次数只作为成本护栏。
3. **到期不没收**：Premium 期间生成的东西（故事、问题、风格）到期后照样可读；只是不能再生成新的。
4. **界面自己说明**：付费功能就在原位，带一个小锁（买后变成徽记，同 MaskCopy）；paywall 用真实界面片段说明，不用功能清单段落。
5. **不加分析 SDK**：用 App Store Connect 的订阅数据 + 服务端已有的 quota 计数衡量，隐私承诺不变。
6. **不做间隔重复**（owner 已定）。故事问题提供"回想"，但不排期、不催人复习。

## 3. Premium 的三根支柱

paywall 只讲三件事，每件一个画面。

### 3.1 听 · Listen

| 功能 | 免费 | Premium |
|---|---|---|
| 点一下听词的发音（免费：系统语音，设备上；Premium：自然人声） | ✓ | ✓ |
| **自然人声**（Azure 神经语音，每种语言 3 个可选，设置 → 朗读声音） | – | ✓ |
| **听故事**：整篇朗读，读到的词结高亮，慢速（2.2 起免费用 iPhone 声音） | ✓ | ✓ |
| 例句朗读 | ✓ | ✓ |

- 第一版用 `AVSpeechSynthesizer`：12 种学习语言 Apple 都有增强语音；`willSpeakRangeOfSpeechString` 直接给出高亮范围；离线、零服务器成本、**不改隐私政策**。
- 设备上没下载增强语音时，在听故事的界面给一个"更好的声音"入口，跳到系统设置（只一个按钮，不写说明）。
- 2.2 起 Premium 用服务器神经语音：Azure AI Speech 标准 Neural 语音（不用 HD，贵 2 倍），`POST /speak`，WordBoundary 给逐词时间，app 映射回原文做高亮。
  - 同一段文字 + 同一个声音只合成一次：服务器按 sha256 缓存（Netlify Blobs `tts/v1/`），命中不扣次数；设备上缓存最近 300 段。
  - 次数：免费 5（只给 paywall 试听用），Premium 400；全站每日上限 `ECHOKNOT_SPEECH_DAILY_LIMIT`（默认 1000）。
  - 没 Premium、没开 AI、离线、超限或出错，一律退回系统语音，不报错。
  - 声音试听是 app 内置的录音（36 段，1 MB），免费也能听，不走服务器。
  - 选择存在设备上（UserDefaults），不同步。
  - 2.2 起听故事本身免费（iPhone 声音），Premium 卖的是"声音"。推销只在三个自然的时刻出现，不弹窗、不自动播放：
    1. 免费用户用 iPhone 声音听完一个故事，故事下面淡入一行"用自然人声听一遍"（带锁），点开 paywall。
    2. paywall 的试听卡片：同一段文字（最新故事的前两句，没有故事就用学习语言的日常句子），一排按钮 iPhone / 三个自然人声，点哪个就用哪个读、逐词高亮。差别是听出来的，不是写出来的。
    3. 设置 → 朗读声音：免费也能试听每个声音（内置录音），标题带锁，底下一个"解锁自然人声"。
  - paywall 试听自然人声走服务器免费额度（每天 5 次，同一段文字命中缓存不扣）；没开 AI 或额度用完就放该声音的内置录音，保证听到的确实是那个声音。
- UI：StoryCard 和 EchoDetailView 加一个播放按钮；播放时底部 `safeAreaBar` 显示进度、语速、单句重复；正文里当前句用 `highlight`。

### 3.2 更深 · Go deeper

| 功能 | 免费 | Premium |
|---|---|---|
| 基础释义（释义、例句、纠正拼写） | 30/天（不变） | 200/天 |
| **完整词条**（语法变形、短语、近义词、词源） | 5/天 | 不限（200/天护栏） |
| **故事风格**：对话、日记、新闻、书信、童话 | 普通故事 | ✓ |
| **故事长度** 5–15 句（逐篇选） | 5–10 | 5–15 |
| **回想练习**（已做，2.1）：故事下"练习这些词"，随机取 3 个词各写一个新句子挖空，填完核对 | – | 30/天 |
| **造句批改**（已做，2.1）：词结页"你的句子"，AI 最少改动地纠正并逐条说明，可设为例句 | – | 100/天 |
| **语境释义**：用"在哪遇到"的那句话给出这个语境下的意思 | – | ✓ |
| **解释一句话**：粘贴 / 拍照 / 从照片取一句话 → 逐词拆解 → 勾选几个词一次存成词结，那句话自动填进"在哪遇到" | – | ✓ |
| 故事 | 3/天（现 10） | 30/天 |

- **完整词条** 是现在最自然的付费点：Knot 页已经有"Add grammar and more"按钮，免费额度用完后按钮旁出现锁。
- **回想练习** 是回想，不是间隔重复：不排期、不推送，挂在故事下面，做不做随意。题目是**新句子**（不是故事原句，否则抄一下就对），提示是整句译文，让人从意思回想出词形。理解题试过，Qwen 出的干扰项质量差，先不做。
- 实测（2026-12-03，qwen3.5-plus，不开思考）：练习句大约每 6–9 句有一处语法错（冠词、格、反身代词）。所以服务端多调一次"母语校对"，有疑问的题直接丢掉、不让它改（它改的时候会把空格弄丢），再做结构校验（一个空、答案非空、词在请求的列表里）。校对看的是**填好答案的整句**，并且先写出错误再给 ok：只给"空 + 答案"时它漏掉了 het regen、in deze kleine café 这类冠词错误；太严的说法又会把正确的句子也丢掉，三题常只剩一题。现在的写法在已知样例上抓到全部真错误，正确句基本都留下。仍可能漏网；以后可以只给校对这一步开思考模式或换更强的模型再测。模型偶尔写 `___ .`，服务端去掉句号、逗号前的空格。
- **造句批改** 的说明必须是 `from → to → why`，服务端只保留"原句里真有 from、改后句里真有 to"的条目（`...` 表示分开的片段），否则模型会编出没做的改动。
- 练习题只缓存在内存里，不进 Echo 记录：加字段会被 `firestore.rules` 拒绝，2.0 也会覆盖掉（见 6.4）。
- **解释一句话** 用 VisionKit（`DataScannerViewController` / `ImageAnalysisInteraction`）在设备上识别文字，只把选中的那一句发给服务器。
- **语境释义 和 解释一句话 会把句子发出设备**，现在隐私政策写的是"where you met a word 不发送"。必须同一次改动里更新 PRIVACY.md、网站隐私段、`PrivacyInfo.xcprivacy`（类型仍是 Other User Content，不新增类型）。

### 3.3 留住 · Keep it

| 功能 | 免费 | Premium |
|---|---|---|
| 导出 JSON / PDF，导入 JSON | ✓ | ✓ |
| **备份与多设备同步**（Sign in with Apple） | – | ✓ |
| **导出到 Anki**（CSV，可直接导入 Anki / 其他记忆卡片应用） | – | ✓ |
| 桌面小组件：今日词结、今日一句 | ✓ | ✓ |
| 分享扩展：在 Safari 等里选中词 → 存成词结 | ✓ | ✓ |

- 买完后的感谢页里直接放 Sign in with Apple 按钮，一步开备份；以后在 Settings 也能开。
- 小组件和分享扩展放免费版：它们让人每天回来、多存词，是付费漏斗的上游。

## 4. 定价与订阅（App Store Connect）

| 项 | 建议 |
|---|---|
| 产品 | 现有 `…premium.monthly` + 新增 `…premium.yearly`，同一订阅组 `22075200` |
| 年订阅价 | 约等于 6 个月月费（例：月 $4.99 → 年 $29.99），具体价位 owner 定 |
| 免费试用 | 只给年订阅：1 周 introductory offer |
| 家庭共享 | 开 |
| 账单宽限期 | 开（16 天） |
| 挽回优惠 | 2.4 起用 win-back offer（iOS 18+）给已流失用户 |
| 终身买断 | 不做：AI 有持续成本 |

`SubscriptionStoreView` 会自动显示试用、价格、续费条款，不需要自己写。

## 5. 付费入口与 paywall

入口只有这四个，不加弹窗、不加横幅：

1. **Settings → Echoknot Premium**（已有）。
2. **额度用完的提示**：故事 / 完整词条用完时，提示里多一个"Premium"按钮（已是 Premium 则不显示）。
3. **锁着的控件就在原位**：故事风格菜单、长度、播放按钮、Explain、Anki 导出。点它打开 paywall，并把对应那一页排在第一。
4. **Onboarding 最后一页之后不加**（避免第一次打开就推销，App Review 也更顺）。

Paywall（仍是 `SubscriptionStoreView`，替换 `marketingContent`）：

- 顶部一个横向翻页，三页对应三根支柱，每页是**真实界面的缩小版**：
  - 听：一张故事卡，当前句高亮、底部播放条；
  - 更深：一个 Forms 网格 + 故事下的一道挖空题；
  - 留住：两台设备上同一个词结书，中间一个云。
- 每页一行标题（"Listen to your stories" 等），不写段落。
- 下面是系统的产品选择（年订阅默认选中）、恢复购买、兑换码、条款。

## 6. 技术方案

### 6.1 一个付费接缝

- 新 `Domain/PremiumFeature.swift`：`enum PremiumFeature { listen, fullEntry, storyStyles, storyQuestions, meaningInContext, explain, backup, ankiExport }`。
- `AccountModel.allows(_ feature:) -> Bool`，以后所有判断只走这里。
- `RootView` 持有唯一的 paywall sheet，经环境值 `\.showPaywall: (PremiumFeature?) -> Void` 给各屏；`PaywallView` 从 Settings 移到 `Features/Premium/`。
- 小锁 / 徽记做成 Theme 里的一个组件（`PremiumLock`），遵守 DESIGN.md。

### 6.2 StoreKit

- `PremiumEntitlementService`：`productID: String?` → `productIDs: [String]`；Info.plist / xcconfig 换成 `PREMIUM_SUBSCRIPTION_GROUP_ID` + 产品列表。
- 判断 Premium 用"同一订阅组里任意有效交易"，`currentEntitlementJWS()` 返回其中一个。
- `PaywallView` 改用 `SubscriptionStoreView(groupID:)`。
- 新增 `Echoknot.storekit` 配置文件（project.yml 里挂到 scheme），本地测试试用、宽限期、退款、升降级。
- **宽限期要核对**：客户端 `currentEntitlements` 可能在宽限期内仍算有效，而服务端 `premiumFromTransaction` 只看 `expiresDate`，会按免费额度算。需要客户端同时发 `RenewalInfo` 的 JWS，服务端读 `gracePeriodExpiresDate`。

### 6.3 服务端（tang-spark.no `netlify/echoknot/`）

**必须先于 App 发布上线**，否则年订阅用户在服务端被当成免费用户。

- `entitlement.mjs`：`PREMIUM_PRODUCT_ID` → `PREMIUM_PRODUCT_IDS`（集合）；可选读续订信息处理宽限期。
- `quota.mjs`：`LIMITS` 增加 `full`、`explain`、`context`；`echo` 免费 10 → 3（视第 7 节决定）。现在 `enrich` 一个桶同时算 basic 和 full，要拆开。
- `api-v1.mjs` + `prompts.mjs`（提示词只放服务端）：
  - `echo` 接受 `style`、`sentences` 最大 15、`questions: true`（同一次调用返回题目，不多花一次）；
  - 新 `enrich` 参数 `context`（语境释义）；
  - 新路由 `explain`：一句话 → 逐词（原形、释义、词性）+ 整句翻译。
- 已做：`practice`（1–3 个词 → 练习题，二次校对）、`check`（词 + 句子 → 批改）。免费额度为 0，免费用户直接得到 403 `premium_required`，不花钱。
- Premium 专属参数由服务端按 tier 校验，不信任客户端。

### 6.4 数据与同步：新字段不能加在旧记录上

这是最容易踩的坑：

- `firestore.rules` 对 knot / echo / prefs 用 `keys().hasOnly([...])`，多一个字段 2.1 就写不进去；
- 2.0 用 `setData` 整条覆盖、`Codable` 丢掉不认识的键：另一台设备上的 2.0 一改收藏，2.1 写的新字段就没了；
- prefs 规则限定 `echoSentences` 5–10。

所以：

- **故事的风格、长度、题目、作答** 放进新记录 `EchoExtra`（id = echo id），新 SQLite 表 `echo_extra`、新集合 `users/{uid}/echoExtras/{id}`，走现有的 per-record 同步（newer-wins、tombstone）。2.0 不认识这个集合，不会碰它。
- **语速等新设置** 放设备本地（`@AppStorage`），不进同步的 Preferences。
- **故事长度** 逐篇选，不改 `Preferences.echoSentences` 的范围。
- `firestore.rules` 加 `validEchoExtra`，同样随 App 之前发布。
- `LibraryTransfer` 的 JSON 导出 / 导入带上 extras（旧文件没有也能导入）。

### 6.5 新 target

- `EchoknotShare`（Share Extension）和 `EchoknotWidgets`（WidgetKit）写进 `project.yml`，App Group 共享 SQLite（只读给小组件；分享扩展写入一个待处理队列，主 App 启动时合并，避免两个进程同时写 GRDB）。

### 6.6 测试

- 单元：`allows(_:)` 在各状态下的结果；Premium 到期后 extras 仍可读；`EchoExtra` 同步（FakeRemote）；老导出文件导入。
- 服务端：产品集合、宽限期、新额度桶、tier 校验 style / 15 句。
- StoreKit 配置文件下的 UI 冒烟：试用 → 购买 → 退款 → 锁回来。
- 真机：购买、恢复、家庭共享、宽限期（沙盒加速续订）。

## 7. 需要 owner 决定

1. **免费额度要不要收紧？** 建议：基础释义 30 不动；完整词条单独 5/天；故事 10 → 3/天。先读 Netlify Blobs 里 `quota/{uid}/{day}` 的分布再定：如果几乎没人一天写超过 3 个故事，收紧不会伤人；反之保持 10。
2. **价格**：月 / 年各多少，年订阅是否带 1 周试用。
3. **是否允许发送"在哪遇到"的句子**（语境释义、解释一句话需要）。不允许就砍掉这两项，3.2 只剩完整词条、故事风格、故事问题。
4. **听故事先用系统语音**（零成本、零隐私改动），还是一开始就上服务器神经语音。

## 8. 分阶段

| 版本 | 内容 | 服务端 | 隐私改动 | 量 |
|---|---|---|---|---|
| **2.1 基础** | 真机验证购买；年订阅 + 试用；产品集合；宽限期；统一 paywall（三页画面）与四个入口；买后一步开备份；StoreKit 配置文件；免费：听词发音；Premium：听故事 | 产品集合、宽限期 | 无 | M |
| **2.2 故事** | 故事风格、5–15 句、故事问题；`EchoExtra` 记录与同步；完整词条额度拆分；（如决定）故事 3/天 | echo 参数、新额度桶、rules | 无 | M |
| **2.3 语境** | 语境释义；解释一句话（粘贴 / 相机 / 照片）；分享扩展（免费） | enrich `context`、`explain` 路由 | **有**：句子发送 | L |
| **2.4 留住** | Anki CSV 导出；小组件（免费）；挽回优惠 | 无 | 无 | S |
| 以后 | 服务器神经语音；设备上 Foundation Models 承担免费基础释义以降成本；Mac（iPad app 上 Mac） | 视情况 | 视情况 | – |

每一版的服务端和 rules 都先上线，再提交 App 审核。每版更新 docs/APP_STORE.md 的审核备注（说明新的 Premium 内容在哪里能看到）和 CHANGELOG.md。

## 9. 怎么判断有没有用

- App Store Connect：试用开始数、试用→付费转化、月 / 年占比、第 2 个月留存、退款。
- 服务端 quota 计数（已有，不新增收集）：每天 Premium uid 数；免费用户里碰到故事 / 完整词条上限的比例，看上限设得是否合适。
- 2.1 上线 4 周后看一次，再决定 2.2 的额度。
