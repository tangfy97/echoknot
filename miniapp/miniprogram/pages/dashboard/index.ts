// @ts-nocheck
import core = require("@echoknot/core");
import { echoknotStore } from "../../services/store";
import { languageLabel, proficiencyLabel, relativeSyncLabel } from "../../utils/view";

let unsubscribe: (() => void) | null = null;
const RECENT_WORD_LIMIT = 3;

function renderSnapshot(snapshot: any) {
  const words = echoknotStore.getSortedWords();
  return {
    initialized: snapshot.initialized,
    showRecentPreview: snapshot.state.settings.showRecentPreview,
    summary: {
      wordCount: words.length,
      streakCount: snapshot.state.settings.streakCount,
      targetLanguageLabel: languageLabel(snapshot.state.settings.targetLanguage),
      proficiencyLabel: proficiencyLabel(snapshot.state.settings.proficiencyLevel),
      syncLabel: relativeSyncLabel(snapshot)
    },
    recentWords: words.slice(0, RECENT_WORD_LIMIT)
  };
}

Page({
  data: {
    initialized: false,
    showRecentPreview: true,
    summary: {
      wordCount: 0,
      streakCount: 0,
      targetLanguageLabel: "",
      proficiencyLabel: "",
      syncLabel: ""
    },
    recentWords: [],
    allWords: [],
    hasMore: false
  },

  onLoad() {
    unsubscribe = echoknotStore.subscribe((snapshot) => {
      if (snapshot.initialized && !snapshot.state.settings.onboardingSeen) {
        wx.reLaunch({ url: "/pages/onboarding/index" });
        return;
      }
      this.setData(renderSnapshot(snapshot));
    });
  },

  onUnload() {
    if (unsubscribe) unsubscribe();
  },

  onGoAdd() {
    wx.redirectTo({ url: "/pages/add-word/index" });
  },

  onGoDictionary() {
    wx.redirectTo({ url: "/pages/dictionary/index" });
  },

  onOpenWord(event: any) {
    const wordId = event.detail.id;
    if (!wordId) return;
    wx.navigateTo({ url: `/pages/word-detail/index?id=${wordId}` });
  }
});
