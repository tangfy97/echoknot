// @ts-nocheck
import core = require("@echoknot/core");
import { echoknotStore } from "../../services/store";

let unsubscribe: (() => void) | null = null;

function pickWords(query: string) {
  return echoknotStore.getSortedWords().filter((word) =>
    core.matchesSearchText(query, [word.word, word.translation, word.context, word.sampleUsage])
  );
}

function decorateWords(words: any[], selectedIds: string[]) {
  return words.map((word) => ({
    ...word,
    selected: selectedIds.includes(word.id)
  }));
}

Page({
  data: {
    query: "",
    words: [] as any[],
    selectedIds: [] as string[],
    activeEcho: null as any,
    recentEchos: [] as any[],
    favoriteEchos: [] as any[],
    showTranslation: false,
    isGenerating: false
  },

  onLoad() {
    unsubscribe = echoknotStore.subscribe((snapshot) => {
      this.setData({
        words: decorateWords(pickWords(this.data.query), this.data.selectedIds),
        recentEchos: snapshot.state.recentEchos,
        favoriteEchos: snapshot.state.favoriteEchos,
        activeEcho: this.data.activeEcho || snapshot.state.recentEchos[0] || null
      });
    });
  },

  onUnload() {
    if (unsubscribe) unsubscribe();
  },

  onInputQuery(event: any) {
    const query = event.detail.value || "";
    this.setData({
      query,
      words: decorateWords(pickWords(query), this.data.selectedIds)
    });
  },

  onToggleWord(event: any) {
    const wordId = event.detail.id;
    const selectedIds = new Set(this.data.selectedIds);
    if (selectedIds.has(wordId)) {
      selectedIds.delete(wordId);
    } else {
      selectedIds.add(wordId);
    }
    this.setData({
      selectedIds: Array.from(selectedIds),
      words: decorateWords(pickWords(this.data.query), Array.from(selectedIds))
    });
  },

  onQuickSelectRecent() {
    const selectedIds = echoknotStore.getSortedWords().slice(0, 5).map((word) => word.id);
    this.setData({
      selectedIds,
      words: decorateWords(pickWords(this.data.query), selectedIds)
    });
  },

  onClearSelected() {
    this.setData({
      selectedIds: [],
      words: decorateWords(pickWords(this.data.query), [])
    });
  },

  onShowSource() {
    this.setData({ showTranslation: false });
  },

  onShowTranslation() {
    this.setData({ showTranslation: true });
  },

  async onGenerate() {
    const selectedWords = echoknotStore
      .getSortedWords()
      .filter((word) => this.data.selectedIds.includes(word.id))
      .slice(0, 8);

    this.setData({ isGenerating: true });
    wx.showLoading({ title: "正在生成" });

    try {
      const story = await echoknotStore.generateEcho(selectedWords);
      const echo = echoknotStore.saveEcho(story, selectedWords);
      this.setData({
        activeEcho: echo,
        showTranslation: false
      });
    } catch (error: any) {
      wx.showToast({
        title: error?.message || "生成失败",
        icon: "none"
      });
    } finally {
      wx.hideLoading();
      this.setData({ isGenerating: false });
    }
  },

  onOpenEcho(event: any) {
    this.setData({
      activeEcho: event.currentTarget.dataset.echo,
      showTranslation: false
    });
  },

  onToggleFavorite(event: any) {
    echoknotStore.toggleFavoriteEcho(event.currentTarget.dataset.id);
  },

  onDeleteEcho(event: any) {
    echoknotStore.deleteEcho(event.currentTarget.dataset.id);
  }
});
