"use strict";

const DAILY_AUTO_FILL_LIMIT = 30;
const DAILY_ECHO_LIMIT = 10;
const MAX_RECENT_ECHOS = 10;
const MAX_FAVORITE_ECHOS = 20;
const PRIMARY_STATE_KEY = "echoknot_state_v1";
const BACKUP_STATE_KEY = "echoknot_state_backup_v1";

const LEARNING_LANGUAGE_OPTIONS = [
  { value: "English", label: "英语" },
  { value: "French", label: "法语" },
  { value: "German", label: "德语" },
  { value: "Spanish", label: "西班牙语" },
  { value: "Dutch", label: "荷兰语" },
  { value: "Norwegian", label: "挪威语" },
  { value: "Swedish", label: "瑞典语" }
];

const SUPPORTED_LANGUAGE_VALUES = new Set(LEARNING_LANGUAGE_OPTIONS.map((item) => item.value));

const LANGUAGE_GRAMMAR_PROFILES = {
  English: {
    languageLabel: "英语",
    summaryPlaceholder: "例如：可数名词 / 不规则动词 / phrasal verb",
    briefHintPlaceholder: "例如：常用于口语；作动词时后面常跟介词",
    article: null,
    fields: [
      { key: "pluralForm", label: "复数", placeholder: "例如：tables" },
      { key: "presentForm", label: "三单 / 现在时", placeholder: "例如：goes / works" },
      { key: "pastForm", label: "过去式", placeholder: "例如：went / worked" },
      { key: "pastParticiple", label: "过去分词", placeholder: "例如：gone / worked", full: true },
      { key: "comparativeForm", label: "比较级", placeholder: "例如：bigger" },
      { key: "superlativeForm", label: "最高级", placeholder: "例如：biggest" }
    ]
  },
  French: {
    languageLabel: "法语",
    summaryPlaceholder: "例如：阳性名词 / 阴性名词 / 第一组动词",
    briefHintPlaceholder: "例如：名词常配 le/la/l’；动词注意变位组别",
    article: { label: "冠词", placeholder: "例如：le / la / l’" },
    fields: [
      { key: "pluralForm", label: "复数", placeholder: "例如：amis" },
      { key: "presentForm", label: "现在时（il/elle）", placeholder: "例如：parle" },
      { key: "pastParticiple", label: "过去分词", placeholder: "例如：parlé", full: true },
      { key: "comparativeForm", label: "比较形式", placeholder: "例如：plus grand" },
      { key: "superlativeForm", label: "最高形式", placeholder: "例如：le plus grand" }
    ]
  },
  German: {
    languageLabel: "德语",
    summaryPlaceholder: "例如：阳性名词 / 不规则动词 / 可分动词",
    briefHintPlaceholder: "例如：名词注意 der/die/das；动词注意强变化或前缀",
    article: { label: "冠词", placeholder: "例如：der / die / das" },
    fields: [
      { key: "pluralForm", label: "复数", placeholder: "例如：Häuser" },
      { key: "presentForm", label: "现在时（三单）", placeholder: "例如：geht" },
      { key: "pastForm", label: "过去式", placeholder: "例如：ging" },
      { key: "pastParticiple", label: "过去分词", placeholder: "例如：gegangen", full: true },
      { key: "comparativeForm", label: "比较级", placeholder: "例如：größer" },
      { key: "superlativeForm", label: "最高级", placeholder: "例如：am größten" }
    ]
  },
  Spanish: {
    languageLabel: "西班牙语",
    summaryPlaceholder: "例如：阳性名词 / 规则动词 / 反身动词",
    briefHintPlaceholder: "例如：名词注意 el/la；动词注意变位和固定搭配",
    article: { label: "冠词", placeholder: "例如：el / la" },
    fields: [
      { key: "pluralForm", label: "复数", placeholder: "例如：libros" },
      { key: "presentForm", label: "现在时（三单）", placeholder: "例如：habla" },
      { key: "pastForm", label: "过去时（三单）", placeholder: "例如：habló" },
      { key: "pastParticiple", label: "过去分词", placeholder: "例如：hablado", full: true },
      { key: "comparativeForm", label: "比较形式", placeholder: "例如：más grande" },
      { key: "superlativeForm", label: "最高形式", placeholder: "例如：el más grande" }
    ]
  },
  Dutch: {
    languageLabel: "荷兰语",
    summaryPlaceholder: "例如：de 词 / het 词 / 不规则动词",
    briefHintPlaceholder: "例如：名词注意 de/het 和小词；动词注意过去式与分词",
    article: { label: "冠词", placeholder: "例如：de / het" },
    fields: [
      { key: "pluralForm", label: "复数", placeholder: "例如：tafels" },
      { key: "diminutiveForm", label: "小词", placeholder: "例如：tafeltje" },
      { key: "presentForm", label: "现在时（三单）", placeholder: "例如：loopt" },
      { key: "pastForm", label: "过去式", placeholder: "例如：liep" },
      { key: "pastParticiple", label: "过去分词", placeholder: "例如：gelopen", full: true },
      { key: "comparativeForm", label: "比较级", placeholder: "例如：groter" },
      { key: "superlativeForm", label: "最高级", placeholder: "例如：grootst" }
    ]
  },
  Norwegian: {
    languageLabel: "挪威语",
    summaryPlaceholder: "例如：en / ei / et 名词，或不规则动词",
    briefHintPlaceholder: "例如：名词注意性别；动词注意现在时、过去时和完成分词",
    article: { label: "冠词 / 性别", placeholder: "例如：en / ei / et" },
    fields: [
      { key: "pluralForm", label: "复数", placeholder: "例如：bøker" },
      { key: "presentForm", label: "现在时", placeholder: "例如：snakker" },
      { key: "pastForm", label: "过去时", placeholder: "例如：snakket" },
      { key: "pastParticiple", label: "过去分词", placeholder: "例如：snakket", full: true }
    ]
  },
  Swedish: {
    languageLabel: "瑞典语",
    summaryPlaceholder: "例如：en / ett 名词，或不规则动词",
    briefHintPlaceholder: "例如：名词注意 en/ett；动词注意现在时、过去时和 supinum",
    article: { label: "冠词 / 性别", placeholder: "例如：en / ett" },
    fields: [
      { key: "pluralForm", label: "复数", placeholder: "例如：böcker" },
      { key: "presentForm", label: "现在时", placeholder: "例如：talar" },
      { key: "pastForm", label: "过去时", placeholder: "例如：talade" },
      { key: "pastParticiple", label: "过去分词 / supinum", placeholder: "例如：talat", full: true }
    ]
  }
};

const DEFAULT_SETTINGS = {
  targetLanguage: "English",
  onboardingSeen: false,
  showRecentPreview: true,
  recentKnotsVisibleCount: 3,
  allKnotsCollapsedCount: 10,
  proficiencyLevel: "beginnerA2",
  echoSentenceLimit: 5,
  dailyAutoFillCount: 0,
  dailyEchoCount: 0,
  dailyAICallDate: "",
  streakCount: 0,
  lastKnotDateString: "",
  lastMutationAtMs: 0,
  lastCloudSyncAtMs: 0
};

const DEFAULT_STATE = {
  vocab: [],
  settings: { ...DEFAULT_SETTINGS },
  recentEchos: [],
  favoriteEchos: []
};

function clone(value) {
  return JSON.parse(JSON.stringify(value));
}

function normalizeTargetLanguage(value) {
  return SUPPORTED_LANGUAGE_VALUES.has(value) ? value : DEFAULT_SETTINGS.targetLanguage;
}

function getLanguageGrammarProfile(language) {
  const normalizedLanguage = normalizeTargetLanguage(language);
  return clone(LANGUAGE_GRAMMAR_PROFILES[normalizedLanguage] || LANGUAGE_GRAMMAR_PROFILES.English);
}

function generateId(prefix = "ek") {
  return `${prefix}_${Date.now()}_${Math.random().toString(36).slice(2, 10)}`;
}

function createEmptyGrammar() {
  return {
    partOfSpeech: "",
    article: "",
    headlineInfo: "",
    briefHint: "",
    pluralForm: "",
    diminutiveForm: "",
    presentForm: "",
    pastForm: "",
    pastParticiple: "",
    comparativeForm: "",
    superlativeForm: "",
    paradigm: [],
    notes: []
  };
}

function normalizeInfoField(value) {
  if (!value || typeof value !== "object") return null;
  const label = typeof value.label === "string" ? value.label.trim() : "";
  const fieldValue = typeof value.value === "string" ? value.value.trim() : "";
  if (!label || !fieldValue) return null;
  return { label, value: fieldValue };
}

function normalizeGrammar(value) {
  if (!value || typeof value !== "object") return undefined;
  const next = createEmptyGrammar();
  next.partOfSpeech = typeof value.partOfSpeech === "string" ? value.partOfSpeech.trim() : "";
  next.article = typeof value.article === "string" ? value.article.trim() : "";
  next.headlineInfo = typeof value.headlineInfo === "string" ? value.headlineInfo.trim() : "";
  next.briefHint = typeof value.briefHint === "string" ? value.briefHint.trim() : "";
  next.pluralForm = typeof value.pluralForm === "string" ? value.pluralForm.trim() : "";
  next.diminutiveForm = typeof value.diminutiveForm === "string" ? value.diminutiveForm.trim() : "";
  next.presentForm = typeof value.presentForm === "string" ? value.presentForm.trim() : "";
  next.pastForm = typeof value.pastForm === "string" ? value.pastForm.trim() : "";
  next.pastParticiple = typeof value.pastParticiple === "string" ? value.pastParticiple.trim() : "";
  next.comparativeForm = typeof value.comparativeForm === "string" ? value.comparativeForm.trim() : "";
  next.superlativeForm = typeof value.superlativeForm === "string" ? value.superlativeForm.trim() : "";
  next.paradigm = Array.isArray(value.paradigm) ? value.paradigm.map(normalizeInfoField).filter(Boolean) : [];
  next.notes = Array.isArray(value.notes) ? value.notes.map(normalizeInfoField).filter(Boolean) : [];

  const hasContent = Object.keys(next).some((key) => {
    const field = next[key];
    if (Array.isArray(field)) return field.length > 0;
    return typeof field === "string" ? field.length > 0 : Boolean(field);
  });

  return hasContent ? next : undefined;
}

function normalizeWordEntry(value) {
  if (!value || typeof value !== "object") return null;
  if (typeof value.word !== "string" || typeof value.translation !== "string") return null;

  return {
    id: typeof value.id === "string" ? value.id : generateId("word"),
    word: value.word.trim(),
    translation: value.translation.trim(),
    sampleUsage: typeof value.sampleUsage === "string" ? value.sampleUsage.trim() : "",
    sampleUsageTranslation:
      typeof value.sampleUsageTranslation === "string" ? value.sampleUsageTranslation.trim() : "",
    context: typeof value.context === "string" ? value.context.trim() : "",
    language:
      typeof value.language === "string"
        ? normalizeTargetLanguage(value.language)
        : DEFAULT_SETTINGS.targetLanguage,
    createdAt:
      typeof value.createdAt === "number"
        ? value.createdAt
        : typeof value.createdAt === "string"
          ? Number(value.createdAt) || Date.now()
          : Date.now(),
    tags: Array.isArray(value.tags) ? value.tags.filter((tag) => typeof tag === "string" && tag.trim()) : [],
    grammar: normalizeGrammar(value.grammar),
    aiExpansion: normalizeAIExpansion(value.aiExpansion)
  };
}

function normalizeAIExpansion(value) {
  if (!value || typeof value !== "object") return undefined;
  return {
    exampleSentence: typeof value.exampleSentence === "string" ? value.exampleSentence.trim() : "",
    briefExplanation: typeof value.briefExplanation === "string" ? value.briefExplanation.trim() : "",
    etymology: typeof value.etymology === "string" ? value.etymology.trim() : "",
    synonyms: Array.isArray(value.synonyms)
      ? value.synonyms.filter((item) => typeof item === "string" && item.trim())
      : [],
    grammar: normalizeGrammar(value.grammar),
    exampleClauses: Array.isArray(value.exampleClauses)
      ? value.exampleClauses.filter((item) => typeof item === "string" && item.trim())
      : []
  };
}

function normalizeEchoStory(value) {
  if (!value || typeof value !== "object") return null;
  if (typeof value.sourceStory !== "string") return null;
  return {
    id: typeof value.id === "string" ? value.id : generateId("echo"),
    language:
      typeof value.language === "string"
        ? normalizeTargetLanguage(value.language)
        : DEFAULT_SETTINGS.targetLanguage,
    sourceStory: value.sourceStory.trim(),
    translationStory:
      typeof value.translationStory === "string"
        ? value.translationStory.trim()
        : typeof value.englishStory === "string"
          ? value.englishStory.trim()
          : "",
    selectedWordIDs: Array.isArray(value.selectedWordIDs)
      ? value.selectedWordIDs.filter((item) => typeof item === "string")
      : [],
    selectedWords: Array.isArray(value.selectedWords)
      ? value.selectedWords.filter((item) => typeof item === "string")
      : [],
    createdAt:
      typeof value.createdAt === "number"
        ? value.createdAt
        : typeof value.createdAt === "string"
          ? Number(value.createdAt) || Date.now()
          : Date.now()
  };
}

function normalizeSettings(value) {
  const settings = value && typeof value === "object" ? value : {};
  return {
    targetLanguage:
      typeof settings.targetLanguage === "string"
        ? normalizeTargetLanguage(settings.targetLanguage)
        : DEFAULT_SETTINGS.targetLanguage,
    onboardingSeen:
      typeof settings.onboardingSeen === "boolean" ? settings.onboardingSeen : DEFAULT_SETTINGS.onboardingSeen,
    showRecentPreview:
      typeof settings.showRecentPreview === "boolean"
        ? settings.showRecentPreview
        : DEFAULT_SETTINGS.showRecentPreview,
    recentKnotsVisibleCount:
      typeof settings.recentKnotsVisibleCount === "number"
        ? settings.recentKnotsVisibleCount
        : DEFAULT_SETTINGS.recentKnotsVisibleCount,
    allKnotsCollapsedCount:
      typeof settings.allKnotsCollapsedCount === "number"
        ? settings.allKnotsCollapsedCount
        : DEFAULT_SETTINGS.allKnotsCollapsedCount,
    proficiencyLevel:
      typeof settings.proficiencyLevel === "string"
        ? settings.proficiencyLevel
        : DEFAULT_SETTINGS.proficiencyLevel,
    echoSentenceLimit:
      typeof settings.echoSentenceLimit === "number"
        ? settings.echoSentenceLimit
        : DEFAULT_SETTINGS.echoSentenceLimit,
    dailyAutoFillCount:
      typeof settings.dailyAutoFillCount === "number"
        ? settings.dailyAutoFillCount
        : DEFAULT_SETTINGS.dailyAutoFillCount,
    dailyEchoCount:
      typeof settings.dailyEchoCount === "number"
        ? settings.dailyEchoCount
        : DEFAULT_SETTINGS.dailyEchoCount,
    dailyAICallDate:
      typeof settings.dailyAICallDate === "string"
        ? settings.dailyAICallDate
        : DEFAULT_SETTINGS.dailyAICallDate,
    streakCount: typeof settings.streakCount === "number" ? settings.streakCount : DEFAULT_SETTINGS.streakCount,
    lastKnotDateString:
      typeof settings.lastKnotDateString === "string"
        ? settings.lastKnotDateString
        : DEFAULT_SETTINGS.lastKnotDateString,
    lastMutationAtMs:
      typeof settings.lastMutationAtMs === "number"
        ? settings.lastMutationAtMs
        : DEFAULT_SETTINGS.lastMutationAtMs,
    lastCloudSyncAtMs:
      typeof settings.lastCloudSyncAtMs === "number"
        ? settings.lastCloudSyncAtMs
        : DEFAULT_SETTINGS.lastCloudSyncAtMs
  };
}

function normalizeState(value) {
  if (!value || typeof value !== "object") return clone(DEFAULT_STATE);
  return {
    vocab: Array.isArray(value.vocab) ? value.vocab.map(normalizeWordEntry).filter(Boolean) : [],
    settings: normalizeSettings(value.settings),
    recentEchos: Array.isArray(value.recentEchos) ? value.recentEchos.map(normalizeEchoStory).filter(Boolean) : [],
    favoriteEchos: Array.isArray(value.favoriteEchos)
      ? value.favoriteEchos.map(normalizeEchoStory).filter(Boolean)
      : []
  };
}

function todayDateString(date = new Date()) {
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, "0");
  const d = String(date.getDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
}

function yesterdayDateString(date = new Date()) {
  const next = new Date(date);
  next.setDate(next.getDate() - 1);
  return todayDateString(next);
}

function withMutationTimestamp(state, timestamp = Date.now()) {
  const next = normalizeState(state);
  next.settings.lastMutationAtMs = timestamp;
  return next;
}

function resetDailyAIQuotaIfNeeded(state, date = new Date()) {
  const next = normalizeState(state);
  const today = todayDateString(date);
  if (next.settings.dailyAICallDate === today) return next;
  next.settings.dailyAutoFillCount = 0;
  next.settings.dailyEchoCount = 0;
  next.settings.dailyAICallDate = today;
  return next;
}

function updateStreakAfterCapture(state, date = new Date()) {
  const next = normalizeState(state);
  const today = todayDateString(date);
  if (next.settings.lastKnotDateString === today) return next;
  const yesterday = yesterdayDateString(date);
  next.settings.streakCount =
    next.settings.lastKnotDateString === yesterday ? next.settings.streakCount + 1 : 1;
  next.settings.lastKnotDateString = today;
  return next;
}

function getRemainingDailyAutoFills(state) {
  return Math.max(0, DAILY_AUTO_FILL_LIMIT - normalizeState(state).settings.dailyAutoFillCount);
}

function getRemainingDailyEchos(state) {
  return Math.max(0, DAILY_ECHO_LIMIT - normalizeState(state).settings.dailyEchoCount);
}

function consumeAutoFillCredit(state, timestamp = Date.now()) {
  const next = withMutationTimestamp(resetDailyAIQuotaIfNeeded(state), timestamp);
  if (next.settings.dailyAutoFillCount < DAILY_AUTO_FILL_LIMIT) {
    next.settings.dailyAutoFillCount += 1;
  }
  return next;
}

function consumeEchoCredit(state, timestamp = Date.now()) {
  const next = withMutationTimestamp(resetDailyAIQuotaIfNeeded(state), timestamp);
  if (next.settings.dailyEchoCount < DAILY_ECHO_LIMIT) {
    next.settings.dailyEchoCount += 1;
  }
  return next;
}

function normalizeLeadingLowercase(value) {
  if (!value) return value;
  return value.charAt(0).toLowerCase() + value.slice(1);
}

function createWordEntry(draft, timestamp = Date.now()) {
  return normalizeWordEntry({
    id: generateId("word"),
    word: typeof draft.word === "string" ? draft.word.trim() : "",
    translation: typeof draft.translation === "string" ? draft.translation.trim() : "",
    sampleUsage: typeof draft.sampleUsage === "string" ? draft.sampleUsage.trim() : "",
    sampleUsageTranslation:
      typeof draft.sampleUsageTranslation === "string" ? draft.sampleUsageTranslation.trim() : "",
    context: typeof draft.context === "string" ? draft.context.trim() : "",
    language:
      typeof draft.language === "string"
        ? normalizeTargetLanguage(draft.language)
        : DEFAULT_SETTINGS.targetLanguage,
    createdAt: timestamp,
    tags: Array.isArray(draft.tags) ? draft.tags : [],
    grammar: draft.grammar,
    aiExpansion: draft.aiExpansion
  });
}

function addWord(state, draft, timestamp = Date.now()) {
  const entry = createWordEntry(draft, timestamp);
  if (!entry) return { state: normalizeState(state), entry: null };
  let next = normalizeState(state);
  next.vocab = [entry, ...next.vocab];
  next = updateStreakAfterCapture(next, new Date(timestamp));
  next = withMutationTimestamp(next, timestamp);
  return { state: next, entry };
}

function editWord(state, id, draft, timestamp = Date.now()) {
  const next = normalizeState(state);
  const index = next.vocab.findIndex((item) => item.id === id);
  if (index < 0) return next;
  const current = next.vocab[index];
  const updated = normalizeWordEntry({
    ...current,
    ...draft,
    id: current.id,
    createdAt: current.createdAt,
    language: draft.language || current.language
  });
  if (!updated) return next;
  next.vocab[index] = updated;
  return withMutationTimestamp(next, timestamp);
}

function deleteWord(state, id, timestamp = Date.now()) {
  const next = normalizeState(state);
  next.vocab = next.vocab.filter((item) => item.id !== id);
  return withMutationTimestamp(next, timestamp);
}

function normalizeWordBookCapitalization(state, timestamp = Date.now()) {
  const next = normalizeState(state);
  next.vocab = next.vocab.map((entry) => {
    let word = normalizeLeadingLowercase(entry.word);
    let grammar = normalizeGrammar(entry.grammar);
    if (entry.language === "Dutch") {
      const lowered = word.toLowerCase();
      const articlePrefix = lowered.startsWith("de ") ? "de" : lowered.startsWith("het ") ? "het" : "";
      if (articlePrefix) {
        word = word.slice(articlePrefix.length + 1).trim();
        grammar = normalizeGrammar({
          ...(grammar || createEmptyGrammar()),
          article: grammar && grammar.article ? grammar.article : articlePrefix,
          partOfSpeech: grammar && grammar.partOfSpeech ? grammar.partOfSpeech : "noun"
        });
      }
    }
    return { ...entry, word, grammar };
  });
  return withMutationTimestamp(next, timestamp);
}

function splitEchoStory(story) {
  const text = typeof story === "string" ? story : "";
  const separator = /\n\s*#{0,6}\s*(?:English|Translation|翻译|翻譯|简体中文翻译|簡體中文翻譯|中文翻译|中文翻譯)\s*[:：]?\s*\n/i;
  const parts = text.split(separator);
  if (parts.length < 2) {
    return { source: text.trim(), translation: "" };
  }
  return { source: parts[0].trim(), translation: parts.slice(1).join("\n").trim() };
}

function makeEchoStory(story, language, words, timestamp = Date.now()) {
  const parsed = splitEchoStory(story);
  return normalizeEchoStory({
    id: generateId("echo"),
    language,
    sourceStory: parsed.source,
    translationStory: parsed.translation,
    selectedWordIDs: Array.isArray(words) ? words.map((word) => word.id) : [],
    selectedWords: Array.isArray(words) ? words.map((word) => word.word) : [],
    createdAt: timestamp
  });
}

function capUniqueEchos(echos, limit) {
  const seen = new Set();
  const output = [];
  for (const echo of echos) {
    if (!echo || seen.has(echo.id)) continue;
    seen.add(echo.id);
    output.push(echo);
    if (output.length >= limit) break;
  }
  return output;
}

function saveGeneratedEcho(state, story, language, words, timestamp = Date.now()) {
  const echo = makeEchoStory(story, language, words, timestamp);
  const next = normalizeState(state);
  next.recentEchos = capUniqueEchos([echo, ...next.recentEchos], MAX_RECENT_ECHOS);
  return { state: withMutationTimestamp(next, timestamp), echo };
}

function toggleFavoriteEcho(state, echoId, timestamp = Date.now()) {
  const next = normalizeState(state);
  const existing = next.favoriteEchos.findIndex((echo) => echo.id === echoId);
  if (existing >= 0) {
    next.favoriteEchos = next.favoriteEchos.filter((echo) => echo.id !== echoId);
    return { state: withMutationTimestamp(next, timestamp), added: false };
  }

  const candidate = [...next.recentEchos, ...next.favoriteEchos].find((echo) => echo.id === echoId);
  if (!candidate) return { state: next, added: false };
  next.favoriteEchos = capUniqueEchos([candidate, ...next.favoriteEchos], MAX_FAVORITE_ECHOS);
  return { state: withMutationTimestamp(next, timestamp), added: true };
}

function deleteEcho(state, echoId, timestamp = Date.now()) {
  const next = normalizeState(state);
  next.recentEchos = next.recentEchos.filter((echo) => echo.id !== echoId);
  next.favoriteEchos = next.favoriteEchos.filter((echo) => echo.id !== echoId);
  return withMutationTimestamp(next, timestamp);
}

function deleteAllEchos(state, timestamp = Date.now()) {
  const next = normalizeState(state);
  next.recentEchos = [];
  next.favoriteEchos = [];
  return withMutationTimestamp(next, timestamp);
}

function hasMeaningfulState(state) {
  const next = normalizeState(state);
  const settings = next.settings;
  return (
    next.vocab.length > 0 ||
    next.recentEchos.length > 0 ||
    next.favoriteEchos.length > 0 ||
    settings.targetLanguage !== DEFAULT_SETTINGS.targetLanguage ||
    settings.onboardingSeen !== DEFAULT_SETTINGS.onboardingSeen ||
    settings.showRecentPreview !== DEFAULT_SETTINGS.showRecentPreview ||
    settings.recentKnotsVisibleCount !== DEFAULT_SETTINGS.recentKnotsVisibleCount ||
    settings.allKnotsCollapsedCount !== DEFAULT_SETTINGS.allKnotsCollapsedCount ||
    settings.proficiencyLevel !== DEFAULT_SETTINGS.proficiencyLevel ||
    settings.echoSentenceLimit !== DEFAULT_SETTINGS.echoSentenceLimit ||
    settings.streakCount > 0 ||
    settings.dailyAutoFillCount > 0 ||
    settings.dailyEchoCount > 0
  );
}

function getEffectiveMutationAtMs(state) {
  const next = normalizeState(state);
  if (next.settings.lastMutationAtMs > 0) return next.settings.lastMutationAtMs;
  const timestamps = next.vocab.map((item) => item.createdAt)
    .concat(next.recentEchos.map((item) => item.createdAt))
    .concat(next.favoriteEchos.map((item) => item.createdAt));
  return timestamps.length ? Math.max(...timestamps) : Date.now();
}

function normalizeStateForCloudSync(state) {
  const next = normalizeState(state);
  if (!hasMeaningfulState(next)) return next;
  if (next.settings.lastMutationAtMs > 0) return next;
  next.settings.lastMutationAtMs = getEffectiveMutationAtMs(next);
  return next;
}

function withCloudSyncTimestamp(state, timestamp) {
  const next = normalizeState(state);
  next.settings.lastCloudSyncAtMs = timestamp;
  if (!next.settings.lastMutationAtMs) {
    next.settings.lastMutationAtMs = timestamp;
  }
  return next;
}

function shouldPreferLocalState(localState, remoteUpdatedAtMs) {
  const local = normalizeStateForCloudSync(localState);
  if (!hasMeaningfulState(local)) return false;
  const lastCloudSyncAtMs = local.settings.lastCloudSyncAtMs;
  const localMutationAtMs = getEffectiveMutationAtMs(local);
  if (!lastCloudSyncAtMs) return true;
  return localMutationAtMs > lastCloudSyncAtMs && localMutationAtMs >= remoteUpdatedAtMs;
}

function resolveSyncAction(localState, remoteState) {
  const local = normalizeStateForCloudSync(localState);
  const remote = remoteState ? normalizeState(remoteState) : null;

  if (!remote || !hasMeaningfulState(remote)) {
    if (hasMeaningfulState(local)) {
      return { decision: "push_local", state: local };
    }
    return { decision: "keep_local", state: local };
  }

  if (!hasMeaningfulState(local)) {
    return { decision: "pull_remote", state: remote };
  }

  if (shouldPreferLocalState(local, remote.settings.lastCloudSyncAtMs || 0)) {
    return { decision: "push_local", state: local };
  }

  return { decision: "pull_remote", state: remote };
}

function sortWordsByCreatedAtDesc(words) {
  return [...words].sort((left, right) => right.createdAt - left.createdAt);
}

function normalizeSearchText(value) {
  return String(value || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .trim();
}

function matchesSearchText(query, fields) {
  const normalized = normalizeSearchText(query);
  if (!normalized) return true;
  const haystack = fields
    .filter(Boolean)
    .map((item) => normalizeSearchText(item))
    .join(" ");
  return normalized
    .split(/\s+/)
    .filter(Boolean)
    .every((token) => haystack.includes(token));
}

function getAnchor(entry) {
  const context = entry && typeof entry.context === "string" ? entry.context.trim() : "";
  if (!context) return "暂无场景";
  return context.split(/[,.，。]/)[0].trim() || "暂无场景";
}

module.exports = {
  DAILY_AUTO_FILL_LIMIT,
  DAILY_ECHO_LIMIT,
  MAX_RECENT_ECHOS,
  MAX_FAVORITE_ECHOS,
  PRIMARY_STATE_KEY,
  BACKUP_STATE_KEY,
  LEARNING_LANGUAGE_OPTIONS,
  LANGUAGE_GRAMMAR_PROFILES,
  DEFAULT_SETTINGS,
  DEFAULT_STATE,
  generateId,
  clone,
  normalizeTargetLanguage,
  getLanguageGrammarProfile,
  createEmptyGrammar,
  normalizeGrammar,
  normalizeWordEntry,
  normalizeEchoStory,
  normalizeSettings,
  normalizeState,
  todayDateString,
  yesterdayDateString,
  withMutationTimestamp,
  resetDailyAIQuotaIfNeeded,
  updateStreakAfterCapture,
  getRemainingDailyAutoFills,
  getRemainingDailyEchos,
  consumeAutoFillCredit,
  consumeEchoCredit,
  createWordEntry,
  addWord,
  editWord,
  deleteWord,
  normalizeWordBookCapitalization,
  splitEchoStory,
  makeEchoStory,
  saveGeneratedEcho,
  toggleFavoriteEcho,
  deleteEcho,
  deleteAllEchos,
  hasMeaningfulState,
  getEffectiveMutationAtMs,
  normalizeStateForCloudSync,
  withCloudSyncTimestamp,
  shouldPreferLocalState,
  resolveSyncAction,
  sortWordsByCreatedAtDesc,
  normalizeSearchText,
  matchesSearchText,
  getAnchor
};
