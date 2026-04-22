const core = require("../../lib/core");
const { echoknotStore } = require("../../services/store");

let unsubscribe = null;

function pickWords(query) {
  return echoknotStore.getSortedWords().filter((word) =>
    core.matchesSearchText(query, [word.word, word.translation, word.context, word.sampleUsage])
  );
}

function decorateWords(words, selectedIds) {
  return words.map((word) => ({
    ...word,
    selected: selectedIds.includes(word.id)
  }));
}

function normalizeEchoSummary(echo) {
  const selectedWords = Array.isArray(echo.selectedWords) ? echo.selectedWords.filter(Boolean) : [];
  const sourceStory = typeof echo.sourceStory === "string" ? echo.sourceStory.trim() : "";
  const translationStory = typeof echo.translationStory === "string" ? echo.translationStory.trim() : "";
  const title = selectedWords.length ? selectedWords.join("、") : "未命名回声";
  const previewSource = sourceStory || translationStory || "这条回声没有可显示的正文";

  return {
    ...echo,
    selectedWords,
    displayTitle: title,
    displayPreview: previewSource.length > 32 ? `${previewSource.slice(0, 32)}…` : previewSource
  };
}

function decorateEchos(snapshot) {
  const favoriteIds = new Set((snapshot.state.favoriteEchos || []).map((echo) => echo.id));
  return (snapshot.state.recentEchos || []).map((echo) => ({
    ...normalizeEchoSummary(echo),
    isFavorite: favoriteIds.has(echo.id)
  }));
}

function resolveActiveEcho(currentEcho, recentEchos) {
  if (!currentEcho) return recentEchos[0] || null;
  const updated = recentEchos.find((echo) => echo.id === currentEcho.id);
  return updated || recentEchos[0] || null;
}

Page({
  data: {
    query: "",
    words: [],
    selectedIds: [],
    activeEcho: null,
    recentEchos: [],
    favoriteEchos: [],
    savedCount: 0,
    showTranslation: false,
    isGenerating: false
  },

  onLoad() {
    unsubscribe = echoknotStore.subscribe((snapshot) => {
      const recentEchos = decorateEchos(snapshot);
      this.setData({
        words: decorateWords(pickWords(this.data.query), this.data.selectedIds),
        recentEchos,
        favoriteEchos: snapshot.state.favoriteEchos,
        savedCount: recentEchos.length,
        activeEcho: resolveActiveEcho(this.data.activeEcho, recentEchos)
      });
    });
  },

  onUnload() {
    if (unsubscribe) unsubscribe();
  },

  onInputQuery(event) {
    const query = event.detail.value || "";
    this.setData({
      query,
      words: decorateWords(pickWords(query), this.data.selectedIds)
    });
  },

  onToggleWord(event) {
    const wordId = event.detail.id;
    const selectedIds = new Set(this.data.selectedIds);
    if (selectedIds.has(wordId)) selectedIds.delete(wordId);
    else selectedIds.add(wordId);
    const ids = Array.from(selectedIds);
    this.setData({
      selectedIds: ids,
      words: decorateWords(pickWords(this.data.query), ids)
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

  onGenerate() {
    const selectedWords = echoknotStore
      .getSortedWords()
      .filter((word) => this.data.selectedIds.includes(word.id))
      .slice(0, 8);

    this.setData({ isGenerating: true });
    wx.showLoading({ title: "正在生成" });

    echoknotStore.generateEcho(selectedWords).then((story) => {
      const echo = echoknotStore.saveEcho(story, selectedWords);
      this.setData({
        activeEcho: echo,
        showTranslation: false
      });
      wx.showToast({
        title: "已保存到回声",
        icon: "success"
      });
      setTimeout(() => {
        if (typeof wx.pageScrollTo === "function") {
          wx.pageScrollTo({
            selector: "#saved-echos",
            duration: 280
          });
        }
      }, 120);
    }).catch((error) => {
      wx.showToast({
        title: error && error.message ? error.message : "生成失败",
        icon: "none"
      });
    }).finally(() => {
      wx.hideLoading();
      this.setData({ isGenerating: false });
    });
  },

  onOpenEcho(event) {
    this.setData({
      activeEcho: event.currentTarget.dataset.echo,
      showTranslation: false
    });
  },

  onToggleFavorite(event) {
    echoknotStore.toggleFavoriteEcho(event.currentTarget.dataset.id);
  },

  onToggleActiveFavorite() {
    if (!this.data.activeEcho) return;
    const added = echoknotStore.toggleFavoriteEcho(this.data.activeEcho.id);
    wx.showToast({
      title: added ? "已收藏当前回声" : "已取消收藏",
      icon: "none"
    });
  },

  onDeleteEcho(event) {
    echoknotStore.deleteEcho(event.currentTarget.dataset.id);
  },

  onDeleteActiveEcho() {
    if (!this.data.activeEcho) return;
    echoknotStore.deleteEcho(this.data.activeEcho.id);
    this.setData({
      activeEcho: null,
      showTranslation: false
    });
  },

  onScrollToSaved() {
    if (typeof wx.pageScrollTo !== "function") return;
    wx.pageScrollTo({
      selector: "#saved-echos",
      duration: 280
    });
  }
});
