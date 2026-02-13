import { WordEntry } from "../types";

export interface AppSettings {
  targetLanguage: string;
  aiQuotaExceeded: boolean;
  showRecentPreview: boolean;
  onboardingSeen: boolean;
  showStoryCard: boolean;
  appLanguage: "system" | "en" | "zh-CN" | "zh-TW" | "nb-NO";
}

export interface PersistedState {
  vocab: WordEntry[];
  settings: AppSettings;
}

const DB_NAME = "echoknot-db";
const STORE_NAME = "kv";
const STATE_KEY = "state";
const LOCAL_KEY = "echoknot_state";

const defaultState: PersistedState = {
  vocab: [],
  settings: {
    targetLanguage: "Dutch",
    aiQuotaExceeded: false,
    showRecentPreview: true,
    onboardingSeen: false,
    showStoryCard: true,
    appLanguage: "system",
  },
};

let dbPromise: Promise<IDBDatabase | null> | null = null;
let writeChain: Promise<void> = Promise.resolve();

const isBrowser = typeof window !== "undefined";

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

const normalizeState = (state: PersistedState | null): PersistedState => {
  if (!state) return defaultState;

  return {
    vocab: Array.isArray(state.vocab) ? state.vocab : [],
    settings: {
      targetLanguage: state.settings?.targetLanguage || defaultState.settings.targetLanguage,
      aiQuotaExceeded: Boolean(state.settings?.aiQuotaExceeded),
      showRecentPreview:
        typeof state.settings?.showRecentPreview === "boolean"
          ? state.settings.showRecentPreview
          : defaultState.settings.showRecentPreview,
      onboardingSeen:
        typeof state.settings?.onboardingSeen === "boolean"
          ? state.settings.onboardingSeen
          : defaultState.settings.onboardingSeen,
      showStoryCard:
        typeof state.settings?.showStoryCard === "boolean"
          ? state.settings.showStoryCard
          : defaultState.settings.showStoryCard,
      appLanguage:
        state.settings?.appLanguage === "en" ||
        state.settings?.appLanguage === "zh-CN" ||
        state.settings?.appLanguage === "zh-TW" ||
        state.settings?.appLanguage === "nb-NO" ||
        state.settings?.appLanguage === "system"
          ? state.settings.appLanguage
          : defaultState.settings.appLanguage,
    },
  };
};

export const loadAppState = async (): Promise<PersistedState> => {
  const fromIDB = normalizeState(await idbRead());
  if (fromIDB.vocab.length || fromIDB.settings.targetLanguage !== defaultState.settings.targetLanguage) {
    return fromIDB;
  }

  const fromLocal = normalizeState(localRead());
  if (fromLocal.vocab.length || fromLocal.settings.targetLanguage !== defaultState.settings.targetLanguage) {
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
