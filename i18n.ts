export type Locale = "en" | "zh-CN" | "zh-TW";
export type LanguagePreference = "system" | Locale;

const messages = {
  en: {
    nav_knots: "Knots",
    nav_echo: "Echo",
    nav_settings: "Set",

    walkthrough_badge: "Quick walk-through",
    walkthrough_step_label: "Step {{current}} / {{total}}",
    walkthrough_next: "Next",
    walkthrough_back: "Back",
    walkthrough_start: "Start using {{brand}}",
    walkthrough_title_1: "Capture moments quickly",
    walkthrough_body_1:
      "When you hear a new word in real life, tap +, save the word, then use AI to fill translation and natural usage.",
    walkthrough_title_2: "Anchor it to a moment",
    walkthrough_body_2:
      "Add a memory anchor like where you heard it. {{brand}} keeps language tied to your daily life, not isolated flashcards.",
    walkthrough_title_3: "Review with echo",
    walkthrough_body_3:
      "Pick specific knots (recent, yesterday, random, or by anchor) and weave a short story to practice context and recall.",
    walkthrough_title_4: "Why we built this",
    walkthrough_body_4:
      "As expats learning new languages, we kept forgetting random words from random moments. We wanted a place that is not flashcards, not a dictionary, not a vocabulary book, but a collection of your life moments in another language.",

    header_home_title: "Welcome back",
    header_home_subtitle: "You have {{count}} knots ready to revisit today.",

    story_title: "Our story",
    story_body:
      "We built {{brand}} as expats learning new languages. We struggled to keep random words from random moments. {{brand}} is not flashcards, not a dictionary, not a vocabulary book. It is your daily life moments captured in the language you want to express.",
    story_replay: "Replay walk-through",

    empty_knots: "No knots yet. Capture your first word to begin.",

    recent_knots: "Recent knots",
    preview_mode: "preview mode",
    all_knots: "All knots",
    by_date: "By date",
    by_anchor: "By anchor",
    no_memory_anchor: "No memory anchor",
    view_details: "View details",
    delete: "Delete",

    modal_close: "Close",
    modal_language: "Language",
    modal_captured: "Captured",
    modal_usage: "Usage",
    modal_no_sample: "No sample sentence saved.",
    modal_memory_anchor: "Memory anchor",
    modal_no_anchor: "No anchor saved.",
    modal_ai_context: "AI context",
    modal_etymology: "Etymology: {{value}}",
    modal_delete_knot: "Delete knot",

    add_title: "Tie a knot",
    add_word_label: "The word",
    add_word_hint: "What did you hear in {{language}}?",
    add_autofill_failed: "Sorry, auto-fill could not run right now: {{message}}",
    add_autofill_info: "AI auto-fill uses Gemini. Free quota can run out, so we’ll keep you informed.",
    add_quota_paused: "AI actions are paused for now because the quota was reached.",
    add_meaning: "Meaning (English)",
    add_meaning_placeholder: "Auto-fills after clicking the bolt",
    add_sample_sentence: "Sample sentence",
    add_sample_sentence_placeholder: "The sentence in target language",
    add_sample_translation_placeholder: "English translation of usage",
    add_memory_anchor: "Memory anchor",
    add_memory_anchor_placeholder: "Where were you and what was happening?",
    add_memory_anchor_quickpick: "Quick picks to help you capture context in seconds.",
    add_capture: "Capture this knot",

    echo_title: "Echo chamber",
    echo_subtitle: "Choose exactly which knots to echo together. Max 8 words per story to control cost.",
    echo_quick_select: "Quick select",
    echo_recent5: "Recent 5",
    echo_yesterday: "From yesterday",
    echo_random5: "Random 5",
    echo_clear: "Clear",
    echo_anchor_prefix: "Anchor: {{anchor}}",
    echo_choose_knots: "Choose knots",
    echo_selected_count: "Selected: {{count}}",
    echo_weaving: "Weaving story...",
    echo_generate: "Generate echo story",
    echo_min_rule: "Choose at least 3 knots. If more than 8 are selected, only the first 8 are used.",
    echo_story_paused: "Story generation is paused for now because the Gemini quota was reached.",
    echo_story_failed: "Sorry, we could not generate the story this time. Please try again.",
    echo_story_heading: "Story",
    echo_english_heading: "English translation",

    settings_title: "Set course",
    settings_learning_direction: "Learning direction",
    settings_dashboard_layout: "Dashboard layout",
    settings_recent_preview: "Show recent knots preview",
    settings_recent_preview_desc: "Keep the larger card preview section above compact lists.",
    settings_story_card: "Show our story card",
    settings_story_card_desc: "Show the product story on home.",
    settings_replay_walkthrough: "Replay first-time walk-through",
    settings_reliability_title: "Reliability notes",
    settings_reliability_body:
      "Knots and settings are persisted using IndexedDB with localStorage fallback. Writes are serialized to avoid race conditions when updates happen quickly.",
    settings_cost_title: "AI cost warning",
    settings_cost_body:
      "Auto-fill and story generation use Gemini API. Free-tier limits can be exhausted, and paid billing may apply depending on your account settings.",
    settings_cost_quota: "Quota is currently exhausted. AI buttons are disabled until quota resets or billing is enabled.",

    settings_app_language: "App language",
    settings_app_language_desc: "You can also use system language in future iOS/Android builds.",
    lang_system: "System default",
    lang_english: "English",
    lang_zh_cn: "简体中文",
    lang_zh_tw: "繁體中文（台灣）",

    confirm_delete: "Untie this knot forever?",

    hint_recent_knots:
      "This keeps the current larger card layout for your latest 3 knots. You can turn it off in settings.",
    hint_all_knots: "Compact rows keep the home screen scalable. Click eye to open full details.",
    hint_word: "Start with the exact word you heard in the target language.",
    hint_memory_anchor:
      "Anchors are real moments where you heard or used the word. They improve recall more than isolated memorization.",
    hint_quick_select:
      "Use shortcuts to avoid sending your entire vocabulary. This keeps costs predictable and output focused.",
    footer_copyright: "© Tang Spark. Built with love from Norway.",
    footer_website: "Website: {{url}}",
  },
  "zh-CN": {
    nav_knots: "词结",
    nav_echo: "回声",
    nav_settings: "设置",

    walkthrough_badge: "快速引导",
    walkthrough_step_label: "第 {{current}} / {{total}} 步",
    walkthrough_next: "下一步",
    walkthrough_back: "上一步",
    walkthrough_start: "开始使用{{brand}}",
    walkthrough_title_1: "快速记录生活中的词",
    walkthrough_body_1: "当你在真实场景里听到新词时，点 + 保存词语，再用 AI 自动补全释义和自然例句。",
    walkthrough_title_2: "把词和瞬间绑定",
    walkthrough_body_2: "写下你当时听到这个词的场景。{{brand}}让语言和生活连接，而不是孤立背词。",
    walkthrough_title_3: "用回声复习",
    walkthrough_body_3: "选择指定词结（最近、昨天、随机或按场景），生成短故事来练习语境记忆。",
    walkthrough_title_4: "我们为什么做它",
    walkthrough_body_4: "我们作为海外生活的学习者，经常忘记在随机时刻学到的词。我们想做的不是闪卡、不是词典、也不是单词本，而是你在另一种语言里的生活瞬间集合。",

    header_home_title: "欢迎回来",
    header_home_subtitle: "你今天有 {{count}} 个词结可以复习。",

    story_title: "我们的故事",
    story_body: "我们在海外学语言时，总是记不住在随机时刻学到的词。{{brand}}不是闪卡，不是词典，也不是单词本。它记录的是你用另一种语言经历的日常瞬间。",
    story_replay: "重新播放引导",

    empty_knots: "还没有词结。先记录你的第一个词吧。",

    recent_knots: "最近词结",
    preview_mode: "预览模式",
    all_knots: "全部词结",
    by_date: "按日期",
    by_anchor: "按场景",
    no_memory_anchor: "暂无场景",
    view_details: "查看详情",
    delete: "删除",

    modal_close: "关闭",
    modal_language: "语言",
    modal_captured: "记录时间",
    modal_usage: "用法",
    modal_no_sample: "还没有保存例句。",
    modal_memory_anchor: "记忆场景",
    modal_no_anchor: "还没有场景描述。",
    modal_ai_context: "AI 语境",
    modal_etymology: "词源：{{value}}",
    modal_delete_knot: "删除词结",

    add_title: "创建词结",
    add_word_label: "这个词",
    add_word_hint: "你在{{language}}里听到了什么词？",
    add_autofill_failed: "抱歉，自动补全暂时不可用：{{message}}",
    add_autofill_info: "AI 自动补全由 Gemini 提供。免费额度可能会用完，我们会及时提醒你。",
    add_quota_paused: "当前额度已达上限，AI 功能暂时暂停。",
    add_meaning: "释义（英文）",
    add_meaning_placeholder: "点击闪电后自动补全",
    add_sample_sentence: "例句",
    add_sample_sentence_placeholder: "目标语言中的句子",
    add_sample_translation_placeholder: "例句英文翻译",
    add_memory_anchor: "记忆场景",
    add_memory_anchor_placeholder: "你当时在哪里？发生了什么？",
    add_memory_anchor_quickpick: "用这些快捷标签，几秒内补全场景。",
    add_capture: "保存这个词结",

    echo_title: "回声舱",
    echo_subtitle: "选择要一起回顾的词结。每次最多 8 个词，控制成本更稳定。",
    echo_quick_select: "快捷选择",
    echo_recent5: "最近 5 个",
    echo_yesterday: "昨天",
    echo_random5: "随机 5 个",
    echo_clear: "清空",
    echo_anchor_prefix: "场景：{{anchor}}",
    echo_choose_knots: "选择词结",
    echo_selected_count: "已选：{{count}}",
    echo_weaving: "正在生成故事...",
    echo_generate: "生成回声故事",
    echo_min_rule: "至少选择 3 个词结。若超过 8 个，只会使用前 8 个。",
    echo_story_paused: "Gemini 额度已达上限，故事生成功能暂时暂停。",
    echo_story_failed: "抱歉，这次生成失败了，请再试一次。",
    echo_story_heading: "故事正文",
    echo_english_heading: "英文翻译",

    settings_title: "设置方向",
    settings_learning_direction: "学习语言",
    settings_dashboard_layout: "主页布局",
    settings_recent_preview: "显示最近词结预览",
    settings_recent_preview_desc: "在紧凑列表上方保留较大的最近词结卡片。",
    settings_story_card: "显示我们的故事卡片",
    settings_story_card_desc: "在首页展示产品故事。",
    settings_replay_walkthrough: "重新播放首次引导",
    settings_reliability_title: "可靠性说明",
    settings_reliability_body: "词结和设置优先保存在 IndexedDB，localStorage 作为后备。写入是串行的，可避免并发更新冲突。",
    settings_cost_title: "AI 费用提醒",
    settings_cost_body: "自动补全和故事生成使用 Gemini API。免费额度可能会耗尽，是否收费取决于你的账户计费设置。",
    settings_cost_quota: "当前额度已用尽。AI 按钮会保持禁用，直到额度恢复或开通计费。",

    settings_app_language: "界面语言",
    settings_app_language_desc: "未来在 iOS/Android 版本中也可跟随系统语言。",
    lang_system: "跟随系统",
    lang_english: "English",
    lang_zh_cn: "简体中文",
    lang_zh_tw: "繁體中文（台灣）",

    confirm_delete: "要永久解开这个词结吗？",

    hint_recent_knots: "这里保留最近 3 个词结的大卡片样式。你可以在设置里关闭。",
    hint_all_knots: "紧凑列表更适合数据增长。点击眼睛图标查看完整详情。",
    hint_word: "先输入你在目标语言里实际听到的词。",
    hint_memory_anchor: "场景来自真实瞬间。比孤立背词更容易长期记住。",
    hint_quick_select: "用快捷方式避免发送整个词库，能更好控制成本并提高生成质量。",
    footer_copyright: "© Tang Spark。来自挪威，用心打造。",
    footer_website: "官网：{{url}}",
  },
  "zh-TW": {
    nav_knots: "詞結",
    nav_echo: "回聲",
    nav_settings: "設定",

    walkthrough_badge: "快速導覽",
    walkthrough_step_label: "第 {{current}} / {{total}} 步",
    walkthrough_next: "下一步",
    walkthrough_back: "上一步",
    walkthrough_start: "開始使用{{brand}}",
    walkthrough_title_1: "快速記錄生活中的詞",
    walkthrough_body_1: "當你在真實場景裡聽到新詞時，點 + 儲存詞語，再用 AI 自動補全釋義與自然例句。",
    walkthrough_title_2: "把詞和瞬間綁定",
    walkthrough_body_2: "寫下你當時聽到這個詞的情境。{{brand}}讓語言和生活連在一起，而不是孤立背詞。",
    walkthrough_title_3: "用回聲複習",
    walkthrough_body_3: "選擇指定詞結（最近、昨天、隨機或按情境），生成短故事來練習語境記憶。",
    walkthrough_title_4: "我們為什麼做它",
    walkthrough_body_4: "我們在海外學語言時，常常忘記在隨機時刻學到的詞。我們想做的不是閃卡、不是字典、也不是單字本，而是你在另一種語言裡的生活瞬間集合。",

    header_home_title: "歡迎回來",
    header_home_subtitle: "你今天有 {{count}} 個詞結可以複習。",

    story_title: "我們的故事",
    story_body: "我們在海外學語言時，總是記不住在隨機時刻學到的詞。{{brand}}不是閃卡，不是字典，也不是單字本。它記錄的是你用另一種語言經歷的日常瞬間。",
    story_replay: "重新播放導覽",

    empty_knots: "還沒有詞結。先記錄你的第一個詞吧。",

    recent_knots: "最近詞結",
    preview_mode: "預覽模式",
    all_knots: "全部詞結",
    by_date: "依日期",
    by_anchor: "依情境",
    no_memory_anchor: "尚無情境",
    view_details: "查看詳情",
    delete: "刪除",

    modal_close: "關閉",
    modal_language: "語言",
    modal_captured: "記錄時間",
    modal_usage: "用法",
    modal_no_sample: "尚未儲存例句。",
    modal_memory_anchor: "記憶情境",
    modal_no_anchor: "尚未填寫情境。",
    modal_ai_context: "AI 語境",
    modal_etymology: "詞源：{{value}}",
    modal_delete_knot: "刪除詞結",

    add_title: "建立詞結",
    add_word_label: "這個詞",
    add_word_hint: "你在{{language}}裡聽到了什麼詞？",
    add_autofill_failed: "抱歉，自動補全目前無法使用：{{message}}",
    add_autofill_info: "AI 自動補全由 Gemini 提供。免費額度可能會用完，我們會即時提醒你。",
    add_quota_paused: "目前額度已達上限，AI 功能暫時停用。",
    add_meaning: "釋義（英文）",
    add_meaning_placeholder: "點擊閃電後自動補全",
    add_sample_sentence: "例句",
    add_sample_sentence_placeholder: "目標語言中的句子",
    add_sample_translation_placeholder: "例句英文翻譯",
    add_memory_anchor: "記憶情境",
    add_memory_anchor_placeholder: "你當時在哪裡？發生了什麼？",
    add_memory_anchor_quickpick: "用這些快捷標籤，幾秒內補好情境。",
    add_capture: "儲存這個詞結",

    echo_title: "回聲艙",
    echo_subtitle: "選擇要一起複習的詞結。每次最多 8 個詞，成本更可控。",
    echo_quick_select: "快速選擇",
    echo_recent5: "最近 5 個",
    echo_yesterday: "昨天",
    echo_random5: "隨機 5 個",
    echo_clear: "清空",
    echo_anchor_prefix: "情境：{{anchor}}",
    echo_choose_knots: "選擇詞結",
    echo_selected_count: "已選：{{count}}",
    echo_weaving: "正在生成故事...",
    echo_generate: "生成回聲故事",
    echo_min_rule: "至少選 3 個詞結。若超過 8 個，只會使用前 8 個。",
    echo_story_paused: "Gemini 額度已達上限，故事生成功能暫時停用。",
    echo_story_failed: "抱歉，這次生成失敗了，請再試一次。",
    echo_story_heading: "故事正文",
    echo_english_heading: "英文翻譯",

    settings_title: "設定方向",
    settings_learning_direction: "學習語言",
    settings_dashboard_layout: "首頁版面",
    settings_recent_preview: "顯示最近詞結預覽",
    settings_recent_preview_desc: "在緊湊列表上方保留較大的最近詞結卡片。",
    settings_story_card: "顯示我們的故事卡片",
    settings_story_card_desc: "在首頁顯示產品故事。",
    settings_replay_walkthrough: "重新播放首次導覽",
    settings_reliability_title: "可靠性說明",
    settings_reliability_body: "詞結與設定優先儲存在 IndexedDB，localStorage 作為備援。寫入採串行，可避免併發更新衝突。",
    settings_cost_title: "AI 費用提醒",
    settings_cost_body: "自動補全與故事生成使用 Gemini API。免費額度可能耗盡，是否收費取決於你的帳戶計費設定。",
    settings_cost_quota: "目前額度已用盡。AI 按鈕會保持停用，直到額度恢復或啟用計費。",

    settings_app_language: "介面語言",
    settings_app_language_desc: "未來在 iOS/Android 版本也可跟隨系統語言。",
    lang_system: "跟隨系統",
    lang_english: "English",
    lang_zh_cn: "简体中文",
    lang_zh_tw: "繁體中文（台灣）",

    confirm_delete: "要永久解開這個詞結嗎？",

    hint_recent_knots: "這裡保留最近 3 個詞結的大卡片樣式。你可以在設定裡關閉。",
    hint_all_knots: "緊湊列表更適合資料成長。點眼睛圖示可查看完整詳情。",
    hint_word: "先輸入你在目標語言裡實際聽到的詞。",
    hint_memory_anchor: "情境來自真實瞬間，比孤立背詞更容易長期記住。",
    hint_quick_select: "用快捷方式避免送出整個詞庫，能更好控制成本與生成品質。",
    footer_copyright: "© Tang Spark。來自挪威，用心打造。",
    footer_website: "官網：{{url}}",
  },
} as const;

type MessageKey = keyof typeof messages.en;

export const detectSystemLocale = (): Locale => {
  if (typeof navigator === "undefined") return "en";
  const lang = (navigator.languages?.[0] || navigator.language || "en").toLowerCase();
  if (lang.includes("zh")) {
    if (lang.includes("tw") || lang.includes("hk") || lang.includes("hant")) {
      return "zh-TW";
    }
    return "zh-CN";
  }
  return "en";
};

export const resolveLocale = (pref: LanguagePreference): Locale => {
  if (pref === "system") return detectSystemLocale();
  return pref;
};

export const t = (
  locale: Locale,
  key: MessageKey,
  params?: Record<string, string | number>
): string => {
  const template = messages[locale][key] || messages.en[key] || key;
  if (!params) return template;
  return template.replace(/\{\{(.*?)\}\}/g, (_, token) => {
    const value = params[token.trim()];
    return value === undefined ? "" : String(value);
  });
};

export type { MessageKey };
