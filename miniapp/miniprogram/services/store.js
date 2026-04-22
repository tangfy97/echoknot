const core = require("../lib/core");
const { enableCloud, cloudEnvId } = require("./config");

const listeners = new Set();

class EchoknotStoreImpl {
  constructor() {
    this.state = core.clone(core.DEFAULT_STATE);
    this.initialized = false;
    this.syncStatus = "idle";
    this.syncMessage = "尚未同步";
    this.profile = null;
    this.syncTimer = null;
    this.initPromise = null;
  }

  getSnapshot() {
    return {
      state: core.normalizeState(this.state),
      initialized: this.initialized,
      syncStatus: this.syncStatus,
      syncMessage: this.syncMessage,
      profile: this.profile
    };
  }

  subscribe(listener) {
    listeners.add(listener);
    listener(this.getSnapshot());
    return () => listeners.delete(listener);
  }

  emit() {
    const snapshot = this.getSnapshot();
    listeners.forEach((listener) => listener(snapshot));
  }

  safeGetStorage(key) {
    try {
      return wx.getStorageSync(key);
    } catch (_error) {
      return null;
    }
  }

  readLocalState() {
    const primary = this.safeGetStorage(core.PRIMARY_STATE_KEY);
    const normalizedPrimary = core.normalizeState(primary);
    if (core.hasMeaningfulState(normalizedPrimary)) {
      return normalizedPrimary;
    }

    const backup = this.safeGetStorage(core.BACKUP_STATE_KEY);
    const normalizedBackup = core.normalizeState(backup);
    return core.hasMeaningfulState(normalizedBackup) ? normalizedBackup : core.clone(core.DEFAULT_STATE);
  }

  persistLocalState() {
    try {
      wx.setStorageSync(core.PRIMARY_STATE_KEY, this.state);
      wx.setStorageSync(core.BACKUP_STATE_KEY, this.state);
    } catch (_error) {}
  }

  init() {
    if (this.initPromise) return this.initPromise;

    this.initPromise = Promise.resolve().then(() => {
      this.state = core.resetDailyAIQuotaIfNeeded(this.readLocalState());
      this.persistLocalState();
      this.initialized = true;
      this.emit();
      setTimeout(() => {
        this.syncNow(false);
      }, 0);
      return this.getSnapshot();
    });

    return this.initPromise;
  }

  handleAppShow() {
    if (!this.initialized) return;
    setTimeout(() => {
      this.syncNow(false);
    }, 0);
  }

  handleAppHide() {
    if (!this.initialized) return;
    setTimeout(() => {
      this.syncNow(false);
    }, 0);
  }

  setRuntime(status, message, profile) {
    this.syncStatus = status;
    this.syncMessage = message;
    if (profile !== undefined) this.profile = profile;
    this.emit();
  }

  setState(next, options) {
    this.state = core.normalizeState(next);
    if (!options || options.persist !== false) {
      this.persistLocalState();
    }
    this.emit();
    if (!options || options.scheduleSync !== false) {
      this.scheduleSync();
    }
  }

  scheduleSync() {
    if (this.syncTimer) clearTimeout(this.syncTimer);
    this.syncTimer = setTimeout(() => {
      this.syncNow(false);
    }, 1200);
  }

  syncNow(manual) {
    if (!enableCloud || !cloudEnvId || cloudEnvId === "请替换为你的云开发环境ID") {
      this.setRuntime("offline", "当前为本地模式，未启用云同步");
      return Promise.resolve(this.getSnapshot());
    }

    if (typeof wx.cloud === "undefined") {
      this.setRuntime("offline", "当前环境未启用云开发");
      return Promise.resolve(this.getSnapshot());
    }

    this.setRuntime("syncing", manual ? "正在同步…" : "正在检查云端更新…");

    return wx.cloud.callFunction({
      name: "syncState",
      data: {
        action: "sync",
        state: this.state,
        clientMutationAtMs: this.state.settings.lastMutationAtMs,
        clientCloudSyncAtMs: this.state.settings.lastCloudSyncAtMs
      }
    }).then((result) => {
      console.log("[syncState] raw result", result);
      const payload = result.result || {};
      if (!payload.ok) {
        console.log("[syncState] unexpected payload", payload);
        throw new Error(payload.error && payload.error.message ? payload.error.message : "同步失败");
      }
      if (payload.state) {
        this.setState(payload.state, { persist: true, scheduleSync: false });
      }
      this.setRuntime(
        "synced",
        payload.syncDecision === "push_local" ? "已同步到云端" : "已拉取云端最新数据",
        payload.profile || null
      );
      return this.getSnapshot();
    }).catch((error) => {
      console.error("[syncState] callFunction failed", error);
      this.setRuntime("error", error && error.message ? error.message : "同步失败");
      return this.getSnapshot();
    });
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

  updateSettings(patch) {
    const next = core.withMutationTimestamp({
      ...this.state,
      settings: {
        ...this.state.settings,
        ...patch
      }
    });
    this.setState(next);
  }

  addWord(draft) {
    const result = core.addWord(this.state, draft);
    this.setState(result.state);
    return result.entry;
  }

  editWord(wordId, draft) {
    this.setState(core.editWord(this.state, wordId, draft));
  }

  deleteWord(wordId) {
    this.setState(core.deleteWord(this.state, wordId));
  }

  normalizeWords() {
    this.setState(core.normalizeWordBookCapitalization(this.state));
  }

  saveEcho(story, words) {
    const saved = core.saveGeneratedEcho(this.state, story, this.state.settings.targetLanguage, words);
    const next = core.consumeEchoCredit(saved.state);
    this.setState(next);
    return saved.echo;
  }

  toggleFavoriteEcho(echoId) {
    const result = core.toggleFavoriteEcho(this.state, echoId);
    this.setState(result.state);
    return result.added;
  }

  deleteEcho(echoId) {
    this.setState(core.deleteEcho(this.state, echoId));
  }

  clearEchos() {
    this.setState(core.deleteAllEchos(this.state));
  }

  resetAllData() {
    this.setState(core.clone(core.DEFAULT_STATE));
  }

  autoFillWord(word) {
    const remaining = core.getRemainingDailyAutoFills(this.state);
    if (!String(word || "").trim()) {
      return Promise.reject(new Error("请先输入词语"));
    }
    if (remaining <= 0) {
      return Promise.reject(new Error("今天的自动补全次数已用完"));
    }
    if (!enableCloud || !cloudEnvId || cloudEnvId === "请替换为你的云开发环境ID") {
      return Promise.reject(new Error("AI 功能未启用，请先开通并配置云开发"));
    }

    return wx.cloud.callFunction({
      name: "ai",
      data: {
        action: "autofill",
        word,
        targetLanguage: this.state.settings.targetLanguage,
        proficiencyLevel: this.state.settings.proficiencyLevel
      }
    }).then((result) => {
      const payload = result.result || {};
      if (!payload.ok) {
        throw new Error(payload.error && payload.error.message ? payload.error.message : "自动补全失败");
      }
      this.setState(core.consumeAutoFillCredit(this.state));
      return payload.data;
    }).catch((error) => {
      console.error("[ai] autofill failed", error);
      throw error;
    });
  }

  expandWord(word, language) {
    if (!enableCloud || !cloudEnvId || cloudEnvId === "请替换为你的云开发环境ID") {
      return Promise.reject(new Error("AI 功能未启用，请先开通并配置云开发"));
    }
    return wx.cloud.callFunction({
      name: "ai",
      data: {
        action: "expandWord",
        word,
        targetLanguage: language,
        proficiencyLevel: this.state.settings.proficiencyLevel
      }
    }).then((result) => {
      const payload = result.result || {};
      if (!payload.ok) {
        throw new Error(payload.error && payload.error.message ? payload.error.message : "词条扩展失败");
      }
      return payload.data;
    }).catch((error) => {
      console.error("[ai] expandWord failed", error);
      throw error;
    });
  }

  generateEcho(words) {
    const remaining = core.getRemainingDailyEchos(this.state);
    if (words.length < 3) {
      return Promise.reject(new Error("至少选择 3 个词结才能生成回声"));
    }
    if (remaining <= 0) {
      return Promise.reject(new Error("今天的回声生成次数已用完"));
    }
    if (!enableCloud || !cloudEnvId || cloudEnvId === "请替换为你的云开发环境ID") {
      return Promise.reject(new Error("AI 功能未启用，请先开通并配置云开发"));
    }

    return wx.cloud.callFunction({
      name: "ai",
      data: {
        action: "generateEcho",
        words: words.slice(0, 8).map((item) => ({ word: item.word, translation: item.translation })),
        targetLanguage: this.state.settings.targetLanguage,
        proficiencyLevel: this.state.settings.proficiencyLevel,
        sentenceLimit: this.state.settings.echoSentenceLimit
      }
    }).then((result) => {
      const payload = result.result || {};
      if (!payload.ok) {
        throw new Error(payload.error && payload.error.message ? payload.error.message : "生成回声失败");
      }
      return payload.data && payload.data.story ? payload.data.story : "";
    }).catch((error) => {
      console.error("[ai] generateEcho failed", error);
      throw error;
    });
  }

  getWord(wordId) {
    return this.state.vocab.find((item) => item.id === wordId) || null;
  }

  getSortedWords() {
    return core.sortWordsByCreatedAtDesc(this.state.vocab);
  }

  exportJson() {
    const filePath = `${wx.env.USER_DATA_PATH}/echoknot-export-${Date.now()}.json`;
    const content = JSON.stringify(this.state, null, 2);
    const fs = wx.getFileSystemManager();

    return new Promise((resolve, reject) => {
      fs.writeFile({
        filePath,
        data: content,
        encoding: "utf8",
        success: () => {
          if (typeof wx.shareFileMessage === "function") {
            wx.shareFileMessage({
              filePath,
              fileName: "echoknot-export.json"
            });
            resolve(filePath);
            return;
          }
          wx.setClipboardData({ data: content });
          resolve(filePath);
        },
        fail: reject
      });
    });
  }
}

const echoknotStore = new EchoknotStoreImpl();

module.exports = {
  echoknotStore
};
