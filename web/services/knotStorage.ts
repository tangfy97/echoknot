import { AppFontScale, AppLanguagePreference, AppProficiencyLevel, AppSettings, AppThemeMode, EchoStory, PersistedState, WordEntry } from "../types";

const DB_NAME = "echoknot-db";
const STORE_NAME = "kv";
const STATE_KEY = "state";
const LOCAL_KEY = "echoknot_state";

export const DAILY_AUTO_FILL_LIMIT = 30;
export const DAILY_ECHO_LIMIT = 10;
export const MAX_RECENT_ECHOS = 3;
export const MAX_FAVORITE_ECHOS = 5;

const defaultSettings: AppSettings = {
  targetLanguage: "Dutch",
  aiQuotaExceeded: false,
  showRecentPreview: true,
  onboardingSeen: false,
  showStoryCard: true,
  reliabilityNotesSeen: false,
  hasAcceptedLegalTerms: false,
  appLanguage: "system",
  fontScale: "standard",
  proficiencyLevel: "beginnerA2",
  themeMode: "system",
  recentKnotsVisibleCount: 1,
  allKnotsCollapsedCount: 5,
  echoSentenceLimit: 5,
  dailyAutoFillCount: 0,
  dailyEchoCount: 0,
  dailyAICallDate: "",
  streakCount: 0,
  lastKnotDateString: "",
  lastMutationAtMs: 0,
  lastCloudSyncAtMs: 0,
};

const defaultState: PersistedState = {
  vocab: [],
  settings: defaultSettings,
  recentEchos: [],
  favoriteEchos: [],
};

const FONT_SCALE_VALUES = new Set<AppFontScale>(["standard", "large", "largest"]);
const PROFICIENCY_VALUES = new Set<AppProficiencyLevel>(["beginnerA2", "intermediateB1B2", "advancedC1"]);
const THEME_VALUES = new Set<AppThemeMode>(["system", "light", "dark"]);
const APP_LANGUAGE_VALUES = new Set<AppLanguagePreference>(["system", "en", "zh-CN", "zh-TW"]);

let dbPromise: Promise<IDBDatabase | null> | null = null;
let writeChain: Promise<void> = Promise.resolve();

const isBrowser = typeof window !== "undefined";

const normalizeWordInfoField = (value: unknown) => {
  const field = value as { label?: unknown; value?: unknown } | null;
  const label = typeof field?.label === "string" ? field.label.trim() : "";
  const fieldValue = typeof field?.value === "string" ? field.value.trim() : "";
  return label && fieldValue ? { label, value: fieldValue } : null;
};

const normalizeGrammar = (value: unknown) => {
  const grammar = value as Record<string, unknown> | null;
  if (!grammar || typeof grammar !== "object") return undefined;

  const normalized = {
    partOfSpeech:
      typeof grammar.partOfSpeech === "string"
        ? (grammar.partOfSpeech as string)
        : undefined,
    article: typeof grammar.article === "string" ? grammar.article.trim() : "",
    headlineInfo: typeof grammar.headlineInfo === "string" ? grammar.headlineInfo.trim() : "",
    briefHint: typeof grammar.briefHint === "string" ? grammar.briefHint.trim() : "",
    pluralForm: typeof grammar.pluralForm === "string" ? grammar.pluralForm.trim() : "",
    diminutiveForm: typeof grammar.diminutiveForm === "string" ? grammar.diminutiveForm.trim() : "",
    presentForm: typeof grammar.presentForm === "string" ? grammar.presentForm.trim() : "",
    pastForm: typeof grammar.pastForm === "string" ? grammar.pastForm.trim() : "",
    pastParticiple: typeof grammar.pastParticiple === "string" ? grammar.pastParticiple.trim() : "",
    comparativeForm: typeof grammar.comparativeForm === "string" ? grammar.comparativeForm.trim() : "",
    superlativeForm: typeof grammar.superlativeForm === "string" ? grammar.superlativeForm.trim() : "",
    paradigm: Array.isArray(grammar.paradigm) ? grammar.paradigm.map(normalizeWordInfoField).filter(Boolean) : [],
    notes: Array.isArray(grammar.notes) ? grammar.notes.map(normalizeWordInfoField).filter(Boolean) : [],
  };

  const hasContent = Object.entries(normalized).some(([key, entryValue]) => {
    if (key === "partOfSpeech") return Boolean(entryValue);
    if (Array.isArray(entryValue)) return entryValue.length > 0;
    return typeof entryValue === "string" && entryValue.length > 0;
  });

  return hasContent ? normalized : undefined;
};

const normalizeWordEntry = (value: unknown): WordEntry | null => {
  const entry = value as Record<string, unknown> | null;
  if (!entry || typeof entry !== "object") return null;
  if (typeof entry.id !== "string" || typeof entry.word !== "string" || typeof entry.translation !== "string") {
    return null;
  }

  const aiExpansion = entry.aiExpansion as Record<string, unknown> | undefined;

  return {
    id: entry.id,
    word: entry.word,
    translation: entry.translation,
    sampleUsage: typeof entry.sampleUsage === "string" ? entry.sampleUsage : undefined,
    sampleUsageTranslation:
      typeof entry.sampleUsageTranslation === "string" ? entry.sampleUsageTranslation : undefined,
    context: typeof entry.context === "string" ? entry.context : undefined,
    language: typeof entry.language === "string" ? entry.language : defaultSettings.targetLanguage,
    createdAt:
      typeof entry.createdAt === "number"
        ? entry.createdAt
        : typeof entry.createdAt === "string"
          ? Number(entry.createdAt) || Date.now()
          : Date.now(),
    tags: Array.isArray(entry.tags) ? entry.tags.filter((tag): tag is string => typeof tag === "string") : [],
    grammar: normalizeGrammar(entry.grammar),
    aiExpansion: aiExpansion
      ? {
          exampleSentence:
            typeof aiExpansion.exampleSentence === "string" ? aiExpansion.exampleSentence : "",
          etymology: typeof aiExpansion.etymology === "string" ? aiExpansion.etymology : undefined,
          synonyms: Array.isArray(aiExpansion.synonyms)
            ? aiExpansion.synonyms.filter((item): item is string => typeof item === "string")
            : [],
          grammar: normalizeGrammar(aiExpansion.grammar),
          exampleClauses: Array.isArray(aiExpansion.exampleClauses)
            ? aiExpansion.exampleClauses.filter((item): item is string => typeof item === "string")
            : [],
        }
      : undefined,
  };
};

const normalizeEcho = (value: unknown): EchoStory | null => {
  const echo = value as Record<string, unknown> | null;
  if (!echo || typeof echo !== "object" || typeof echo.id !== "string") return null;

  return {
    id: echo.id,
    language: typeof echo.language === "string" ? echo.language : defaultSettings.targetLanguage,
    sourceStory: typeof echo.sourceStory === "string" ? echo.sourceStory : "",
    englishStory: typeof echo.englishStory === "string" ? echo.englishStory : "",
    selectedWordIDs: Array.isArray(echo.selectedWordIDs)
      ? echo.selectedWordIDs.filter((item): item is string => typeof item === "string")
      : [],
    selectedWords: Array.isArray(echo.selectedWords)
      ? echo.selectedWords.filter((item): item is string => typeof item === "string")
      : [],
    createdAt:
      typeof echo.createdAt === "number"
        ? echo.createdAt
        : typeof echo.createdAt === "string"
          ? Number(echo.createdAt) || Date.now()
          : Date.now(),
  };
};

const openDB = async (): Promise<IDBDatabase | null> => {
  if (!isBrowser || !window.indexedDB) return null;

  if (!dbPromise) {
    dbPromise = new Promise((resolve) => {
      const request = window.indexedDB.open(DB_NAME, 1);

      request.onupgradeneeded = () => {
        const db = request.result;
        if (!db.objectStoreNames.contains(STORE_NAME)) {
          db.createObjectStore(STORE_NAME);
        }
      };

      request.onsuccess = () => resolve(request.result);
      request.onerror = () => resolve(null);
      request.onblocked = () => resolve(null);
    });
  }

  return dbPromise;
};

const idbRead = async (): Promise<PersistedState | null> => {
  const db = await openDB();
  if (!db) return null;

  return new Promise((resolve) => {
    try {
      const tx = db.transaction(STORE_NAME, "readonly");
      const store = tx.objectStore(STORE_NAME);
      const req = store.get(STATE_KEY);
      req.onsuccess = () => resolve((req.result as PersistedState | undefined) || null);
      req.onerror = () => resolve(null);
    } catch {
      resolve(null);
    }
  });
};

const idbWrite = async (state: PersistedState): Promise<boolean> => {
  const db = await openDB();
  if (!db) return false;

  return new Promise((resolve) => {
    try {
      const tx = db.transaction(STORE_NAME, "readwrite");
      const store = tx.objectStore(STORE_NAME);
      store.put(state, STATE_KEY);
      tx.oncomplete = () => resolve(true);
      tx.onerror = () => resolve(false);
      tx.onabort = () => resolve(false);
    } catch {
      resolve(false);
    }
  });
};

const localRead = (): PersistedState | null => {
  if (!isBrowser) return null;
  try {
    const raw = localStorage.getItem(LOCAL_KEY);
    if (!raw) return null;
    return JSON.parse(raw) as PersistedState;
  } catch {
    return null;
  }
};

const localWrite = (state: PersistedState): void => {
  if (!isBrowser) return;
  try {
    localStorage.setItem(LOCAL_KEY, JSON.stringify(state));
  } catch {
    // Ignore best-effort local persistence failures.
  }
};

const normalizeSettings = (value: unknown): AppSettings => {
  const settings = value as Partial<AppSettings> | null;
  return {
    targetLanguage: typeof settings?.targetLanguage === "string" ? settings.targetLanguage : defaultSettings.targetLanguage,
    aiQuotaExceeded: Boolean(settings?.aiQuotaExceeded),
    showRecentPreview:
      typeof settings?.showRecentPreview === "boolean"
        ? settings.showRecentPreview
        : defaultSettings.showRecentPreview,
    onboardingSeen:
      typeof settings?.onboardingSeen === "boolean"
        ? settings.onboardingSeen
        : defaultSettings.onboardingSeen,
    showStoryCard:
      typeof settings?.showStoryCard === "boolean"
        ? settings.showStoryCard
        : defaultSettings.showStoryCard,
    reliabilityNotesSeen:
      typeof settings?.reliabilityNotesSeen === "boolean"
        ? settings.reliabilityNotesSeen
        : defaultSettings.reliabilityNotesSeen,
    hasAcceptedLegalTerms:
      typeof settings?.hasAcceptedLegalTerms === "boolean"
        ? settings.hasAcceptedLegalTerms
        : defaultSettings.hasAcceptedLegalTerms,
    appLanguage:
      APP_LANGUAGE_VALUES.has(settings?.appLanguage as AppLanguagePreference)
        ? (settings?.appLanguage as AppLanguagePreference)
        : defaultSettings.appLanguage,
    fontScale:
      FONT_SCALE_VALUES.has(settings?.fontScale as AppFontScale)
        ? (settings?.fontScale as AppFontScale)
        : defaultSettings.fontScale,
    proficiencyLevel:
      PROFICIENCY_VALUES.has(settings?.proficiencyLevel as AppProficiencyLevel)
        ? (settings?.proficiencyLevel as AppProficiencyLevel)
        : defaultSettings.proficiencyLevel,
    themeMode:
      THEME_VALUES.has(settings?.themeMode as AppThemeMode)
        ? (settings?.themeMode as AppThemeMode)
        : defaultSettings.themeMode,
    recentKnotsVisibleCount:
      typeof settings?.recentKnotsVisibleCount === "number"
        ? settings.recentKnotsVisibleCount
        : defaultSettings.recentKnotsVisibleCount,
    allKnotsCollapsedCount:
      typeof settings?.allKnotsCollapsedCount === "number"
        ? settings.allKnotsCollapsedCount
        : defaultSettings.allKnotsCollapsedCount,
    echoSentenceLimit:
      typeof settings?.echoSentenceLimit === "number"
        ? settings.echoSentenceLimit
        : defaultSettings.echoSentenceLimit,
    dailyAutoFillCount:
      typeof settings?.dailyAutoFillCount === "number"
        ? settings.dailyAutoFillCount
        : defaultSettings.dailyAutoFillCount,
    dailyEchoCount:
      typeof settings?.dailyEchoCount === "number"
        ? settings.dailyEchoCount
        : defaultSettings.dailyEchoCount,
    dailyAICallDate:
      typeof settings?.dailyAICallDate === "string"
        ? settings.dailyAICallDate
        : defaultSettings.dailyAICallDate,
    streakCount:
      typeof settings?.streakCount === "number"
        ? settings.streakCount
        : defaultSettings.streakCount,
    lastKnotDateString:
      typeof settings?.lastKnotDateString === "string"
        ? settings.lastKnotDateString
        : defaultSettings.lastKnotDateString,
    lastMutationAtMs:
      typeof settings?.lastMutationAtMs === "number"
        ? settings.lastMutationAtMs
        : defaultSettings.lastMutationAtMs,
    lastCloudSyncAtMs:
      typeof settings?.lastCloudSyncAtMs === "number"
        ? settings.lastCloudSyncAtMs
        : defaultSettings.lastCloudSyncAtMs,
  };
};

const hasMeaningfulState = (state: PersistedState): boolean => {
  const settings = state.settings;
  return (
    state.vocab.length > 0 ||
    state.recentEchos.length > 0 ||
    state.favoriteEchos.length > 0 ||
    settings.targetLanguage !== defaultSettings.targetLanguage ||
    settings.appLanguage !== defaultSettings.appLanguage ||
    settings.themeMode !== defaultSettings.themeMode ||
    settings.fontScale !== defaultSettings.fontScale ||
    settings.proficiencyLevel !== defaultSettings.proficiencyLevel ||
    settings.onboardingSeen !== defaultSettings.onboardingSeen ||
    settings.showStoryCard !== defaultSettings.showStoryCard ||
    settings.showRecentPreview !== defaultSettings.showRecentPreview ||
    settings.recentKnotsVisibleCount !== defaultSettings.recentKnotsVisibleCount ||
    settings.allKnotsCollapsedCount !== defaultSettings.allKnotsCollapsedCount ||
    settings.echoSentenceLimit !== defaultSettings.echoSentenceLimit ||
    settings.streakCount > 0 ||
    settings.dailyAutoFillCount > 0 ||
    settings.dailyEchoCount > 0
  );
};

const normalizeState = (state: PersistedState | null): PersistedState => {
  if (!state) return defaultState;

  const vocab = Array.isArray(state.vocab) ? state.vocab.map(normalizeWordEntry).filter(Boolean) : [];
  const recentEchos = Array.isArray(state.recentEchos) ? state.recentEchos.map(normalizeEcho).filter(Boolean) : [];
  const favoriteEchos = Array.isArray(state.favoriteEchos)
    ? state.favoriteEchos.map(normalizeEcho).filter(Boolean)
    : [];

  return {
    vocab,
    settings: normalizeSettings(state.settings),
    recentEchos,
    favoriteEchos,
  };
};

export const loadAppState = async (): Promise<PersistedState> => {
  const fromIDB = normalizeState(await idbRead());
  if (hasMeaningfulState(fromIDB)) {
    return fromIDB;
  }

  const fromLocal = normalizeState(localRead());
  if (hasMeaningfulState(fromLocal)) {
    await idbWrite(fromLocal);
    return fromLocal;
  }

  return defaultState;
};

export const saveAppState = async (state: PersistedState): Promise<void> => {
  const snapshot = normalizeState(state);

  writeChain = writeChain
    .then(async () => {
      const wroteIDB = await idbWrite(snapshot);
      if (!wroteIDB) {
        localWrite(snapshot);
      } else {
        localWrite(snapshot);
      }
    })
    .catch(() => {
      localWrite(snapshot);
    });

  return writeChain;
};

export const getDefaultState = (): PersistedState => defaultState;
