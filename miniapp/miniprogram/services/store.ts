// @ts-nocheck
import core = require("@echoknot/core");
import { cloudEnvId, enableCloud } from "./config";

type PersistedState = import("@echoknot/core").PersistedState;
type WordEntry = import("@echoknot/core").WordEntry;

export type SyncStatus = "idle" | "syncing" | "synced" | "error" | "offline";

interface Snapshot {
  state: PersistedState;
  initialized: boolean;
  syncStatus: SyncStatus;
  syncMessage: string;
  profile: {
    userId: string;
  } | null;
}

type Listener = (snapshot: Snapshot) => void;

const listeners = new Set<Listener>();

class EchoknotStoreImpl {
  private state: PersistedState = core.clone(core.DEFAULT_STATE);
  private initialized = false;
  private syncStatus: SyncStatus = "idle";
  private syncMessage = "尚未同步";
  private profile: { userId: string } | null = null;
  private syncTimer: number | null = null;
  private initPromise: Promise<void> | null = null;

  getSnapshot(): Snapshot {
    return {
      state: core.normalizeState(this.state),
      initialized: this.initialized,
      syncStatus: this.syncStatus,
      syncMessage: this.syncMessage,
      profile: this.profile
    };
  }

  subscribe(listener: Listener) {
    listeners.add(listener);
    listener(this.getSnapshot());
    return () => listeners.delete(listener);
  }

  private emit() {
    const snapshot = this.getSnapshot();
    listeners.forEach((listener) => listener(snapshot));
  }

  private readLocalState(): PersistedState {
    const primary = this.safeGetStorage(core.PRIMARY_STATE_KEY);
    const normalizedPrimary = core.normalizeState(primary);
    if (core.hasMeaningfulState(normalizedPrimary)) {
      return normalizedPrimary;
    }

    const backup = this.safeGetStorage(core.BACKUP_STATE_KEY);
    const normalizedBackup = core.normalizeState(backup);
    return core.hasMeaningfulState(normalizedBackup) ? normalizedBackup : core.clone(core.DEFAULT_STATE);
  }

  private safeGetStorage(key: string) {
    try {
      return wx.getStorageSync(key);
    } catch (_error) {
      return null;
    }
  }

  private persistLocalState() {
    try {
      wx.setStorageSync(core.PRIMARY_STATE_KEY, this.state);
      wx.setStorageSync(core.BACKUP_STATE_KEY, this.state);
    } catch (_error) {
      // Ignore storage failures and keep the app usable offline.
    }
  }

  async init() {
    if (this.initPromise) return this.initPromise;

    this.initPromise = (async () => {
      this.state = core.resetDailyAIQuotaIfNeeded(this.readLocalState());
      this.persistLocalState();
      this.initialized = true;
      this.emit();
      setTimeout(() => {
        void this.syncNow(false);
      }, 0);
    })();

    return this.initPromise;
  }

  async handleAppShow() {
    if (!this.initialized) return;
    setTimeout(() => {
      void this.syncNow(false);
    }, 0);
  }

  async handleAppHide() {
    if (!this.initialized) return;
    setTimeout(() => {
      void this.syncNow(false);
    }, 0);
  }

  private setRuntime(status: SyncStatus, message: string, profile?: { userId: string } | null) {
    this.syncStatus = status;
    this.syncMessage = message;
    if (profile !== undefined) this.profile = profile;
    this.emit();
  }

  private setState(next: PersistedState, options?: { persist?: boolean; scheduleSync?: boolean }) {
    this.state = core.normalizeState(next);
    if (options?.persist !== false) {
      this.persistLocalState();
    }
    this.emit();
    if (options?.scheduleSync !== false) {
      this.scheduleSync();
    }
  }

  private scheduleSync() {
    if (this.syncTimer) {
      clearTimeout(this.syncTimer);
    }
    this.syncTimer = setTimeout(() => {
      void this.syncNow(false);
    }, 1200) as unknown as number;
  }

  async syncNow(manual = true) {
    if (!enableCloud || !cloudEnvId || cloudEnvId === "请替换为你的云开发环境ID") {
      this.setRuntime("offline", "当前为本地模式，未启用云同步");
      return this.getSnapshot();
    }

    if (typeof wx.cloud === "undefined") {
      this.setRuntime("offline", "当前环境未启用云开发");
      return this.getSnapshot();
    }

    this.setRuntime("syncing", manual ? "正在同步…" : "正在检查云端更新…");

    try {
      const result = await wx.cloud.callFunction({
        name: "syncState",
        data: {
          action: "sync",
          state: this.state,
          clientMutationAtMs: this.state.settings.lastMutationAtMs,
          clientCloudSyncAtMs: this.state.settings.lastCloudSyncAtMs
        }
      });

      const payload = result.result || {};
      if (!payload.ok) {
        throw new Error(payload.error?.message || "同步失败");
      }

      if (payload.state) {
        this.setState(payload.state, { persist: true, scheduleSync: false });
      }
      this.setRuntime("synced", payload.syncDecision === "push_local" ? "已同步到云端" : "已拉取云端最新数据", payload.profile || null);
      return this.getSnapshot();
    } catch (error: any) {
      this.setRuntime("error", error?.message || "同步失败");
      return this.getSnapshot();
    }
  }

  markOnboardingSeen() {
    const next = core.withMutationTimestamp({
      ...this.state,
      settings: {
        ...this.state.settings,
        onboardingSeen: true
      }
    });
    this.setState(next);
  }

  updateSettings(patch: Partial<PersistedState["settings"]>) {
    const next = core.withMutationTimestamp({
      ...this.state,
      settings: {
        ...this.state.settings,
        ...patch
      }
    });
    this.setState(next);
  }

  addWord(draft: Partial<WordEntry>) {
    const result = core.addWord(this.state, draft);
    this.setState(result.state);
    return result.entry;
  }

  editWord(wordId: string, draft: Partial<WordEntry>) {
    this.setState(core.editWord(this.state, wordId, draft));
  }

  deleteWord(wordId: string) {
    this.setState(core.deleteWord(this.state, wordId));
  }

  normalizeWords() {
    this.setState(core.normalizeWordBookCapitalization(this.state));
  }

  saveEcho(story: string, words: WordEntry[]) {
    const saved = core.saveGeneratedEcho(this.state, story, this.state.settings.targetLanguage, words);
    const next = core.consumeEchoCredit(saved.state);
    this.setState(next);
    return saved.echo;
  }

  toggleFavoriteEcho(echoId: string) {
    const result = core.toggleFavoriteEcho(this.state, echoId);
    this.setState(result.state);
    return result.added;
  }

  deleteEcho(echoId: string) {
    this.setState(core.deleteEcho(this.state, echoId));
  }

  clearEchos() {
    this.setState(core.deleteAllEchos(this.state));
  }

  resetAllData() {
    this.setState(core.clone(core.DEFAULT_STATE));
  }

  async autoFillWord(word: string) {
    const remaining = core.getRemainingDailyAutoFills(this.state);
    if (!word.trim()) {
      throw new Error("请先输入词语");
    }
    if (remaining <= 0) {
      throw new Error("今天的自动补全次数已用完");
    }
    if (!enableCloud || !cloudEnvId || cloudEnvId === "请替换为你的云开发环境ID") {
      throw new Error("AI 功能未启用，请先开通并配置云开发");
    }

    const result = await wx.cloud.callFunction({
      name: "ai",
      data: {
        action: "autofill",
        word,
        targetLanguage: this.state.settings.targetLanguage,
        proficiencyLevel: this.state.settings.proficiencyLevel
      }
    });

    const payload = result.result || {};
    if (!payload.ok) {
      throw new Error(payload.error?.message || "自动补全失败");
    }

    this.setState(core.consumeAutoFillCredit(this.state));
    return payload.data;
  }

  async expandWord(word: string, language: string) {
    if (!enableCloud || !cloudEnvId || cloudEnvId === "请替换为你的云开发环境ID") {
      throw new Error("AI 功能未启用，请先开通并配置云开发");
    }
    const result = await wx.cloud.callFunction({
      name: "ai",
      data: {
        action: "expandWord",
        word,
        targetLanguage: language,
        proficiencyLevel: this.state.settings.proficiencyLevel
      }
    });
    const payload = result.result || {};
    if (!payload.ok) {
      throw new Error(payload.error?.message || "词条扩展失败");
    }
    return payload.data;
  }

  async generateEcho(words: WordEntry[]) {
    const remaining = core.getRemainingDailyEchos(this.state);
    if (words.length < 3) {
      throw new Error("至少选择 3 个词结才能生成回声");
    }
    if (remaining <= 0) {
      throw new Error("今天的回声生成次数已用完");
    }
    if (!enableCloud || !cloudEnvId || cloudEnvId === "请替换为你的云开发环境ID") {
      throw new Error("AI 功能未启用，请先开通并配置云开发");
    }

    const result = await wx.cloud.callFunction({
      name: "ai",
      data: {
        action: "generateEcho",
        words: words.slice(0, 8).map((item) => ({ word: item.word, translation: item.translation })),
        targetLanguage: this.state.settings.targetLanguage,
        proficiencyLevel: this.state.settings.proficiencyLevel,
        sentenceLimit: this.state.settings.echoSentenceLimit
      }
    });

    const payload = result.result || {};
    if (!payload.ok) {
      throw new Error(payload.error?.message || "生成回声失败");
    }
    return payload.data?.story || "";
  }

  getWord(wordId: string) {
    return this.state.vocab.find((item) => item.id === wordId) || null;
  }

  getSortedWords() {
    return core.sortWordsByCreatedAtDesc(this.state.vocab);
  }

  async exportJson() {
    const filePath = `${wx.env.USER_DATA_PATH}/echoknot-export-${Date.now()}.json`;
    const content = JSON.stringify(this.state, null, 2);
    const fs = wx.getFileSystemManager();
    await new Promise<void>((resolve, reject) => {
      fs.writeFile({
        filePath,
        data: content,
        encoding: "utf8",
        success: () => resolve(),
        fail: reject
      });
    });

    if (typeof wx.shareFileMessage === "function") {
      wx.shareFileMessage({
        filePath,
        fileName: "echoknot-export.json"
      });
      return filePath;
    }

    wx.setClipboardData({
      data: content
    });
    return filePath;
  }
}

export type EchodkStore = EchoknotStoreImpl;
export const echoknotStore = new EchoknotStoreImpl();
