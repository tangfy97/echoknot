// @ts-nocheck
import core = require("@echoknot/core");
import { echoknotStore } from "../../services/store";
import { groupWords } from "../../utils/view";

let unsubscribe: (() => void) | null = null;

function buildGroups(query: string, mode: "alphabet" | "language" | "anchor") {
  const filtered = echoknotStore.getSortedWords().filter((word) =>
    core.matchesSearchText(query, [word.word, word.translation, word.context, word.sampleUsage])
  );
  return groupWords(filtered, mode);
}

Page({
  data: {
    query: "",
    groupMode: "alphabet",
    groups: []
  },

  onLoad() {
    unsubscribe = echoknotStore.subscribe(() => {
      this.setData({
        groups: buildGroups(this.data.query, this.data.groupMode as "alphabet" | "language" | "anchor")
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
      groups: buildGroups(query, this.data.groupMode as "alphabet" | "language" | "anchor")
    });
  },

  onChangeGroupMode(event: any) {
    const groupMode = event.currentTarget.dataset.mode;
    this.setData({
      groupMode,
      groups: buildGroups(this.data.query, groupMode)
    });
  },

  onOpenWord(event: any) {
    const wordId = event.detail.id;
    if (!wordId) return;
    wx.navigateTo({ url: `/pages/word-detail/index?id=${wordId}` });
  }
});
