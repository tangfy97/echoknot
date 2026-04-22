// @ts-nocheck
import { echoknotStore } from "../../services/store";

const quickHints = ["通勤路上", "上班开会", "刷视频时", "和朋友聊天", "上课时", "旅行途中"];

let unsubscribe: (() => void) | null = null;

Page({
  data: {
    mode: "create",
    wordId: "",
    word: "",
    translation: "",
    sampleUsage: "",
    sampleUsageTranslation: "",
    context: "",
    tagsText: "",
    article: "",
    pluralForm: "",
    presentForm: "",
    pastForm: "",
    pastParticiple: "",
    isAutoFilling: false,
    quickHints
  },

  onLoad(options: any) {
    const wordId = options?.id || "";
    unsubscribe = echoknotStore.subscribe(() => {
      if (!wordId) return;
      const word = echoknotStore.getWord(wordId);
      if (!word) return;
      this.setData({
        mode: "edit",
        wordId,
        word: word.word,
        translation: word.translation,
        sampleUsage: word.sampleUsage,
        sampleUsageTranslation: word.sampleUsageTranslation,
        context: word.context,
        tagsText: word.tags.join("、"),
        article: word.grammar?.article || "",
        pluralForm: word.grammar?.pluralForm || "",
        presentForm: word.grammar?.presentForm || "",
        pastForm: word.grammar?.pastForm || "",
        pastParticiple: word.grammar?.pastParticiple || ""
      });
    });
  },

  onUnload() {
    if (unsubscribe) unsubscribe();
  },

  onInputField(event: any) {
    const { field } = event.currentTarget.dataset;
    this.setData({ [field]: event.detail.value });
  },

  onApplyHint(event: any) {
    const hint = event.currentTarget.dataset.hint;
    const current = this.data.context.trim();
    this.setData({
      context: current ? `${current}，${hint}` : hint
    });
  },

  async onAutoFill() {
    if (this.data.isAutoFilling) return;
    this.setData({ isAutoFilling: true });
    wx.showLoading({ title: "正在补全" });

    try {
      const data = await echoknotStore.autoFillWord(this.data.word);
      this.setData({
        translation: data.translation || "",
        sampleUsage: data.sampleUsage || "",
        sampleUsageTranslation: data.sampleUsageTranslation || "",
        article: data.grammar?.article || "",
        pluralForm: data.grammar?.pluralForm || "",
        presentForm: data.grammar?.presentForm || "",
        pastForm: data.grammar?.pastForm || "",
        pastParticiple: data.grammar?.pastParticiple || ""
      });
    } catch (error: any) {
      wx.showToast({
        title: error?.message || "自动补全失败",
        icon: "none"
      });
    } finally {
      wx.hideLoading();
      this.setData({ isAutoFilling: false });
    }
  },

  onSave() {
    if (!this.data.word.trim() || !this.data.translation.trim()) {
      wx.showToast({ title: "词语和释义不能为空", icon: "none" });
      return;
    }

    const payload = {
      word: this.data.word,
      translation: this.data.translation,
      sampleUsage: this.data.sampleUsage,
      sampleUsageTranslation: this.data.sampleUsageTranslation,
      context: this.data.context,
      language: echoknotStore.getSnapshot().state.settings.targetLanguage,
      tags: this.data.tagsText
        .split(/[、,，]/)
        .map((item) => item.trim())
        .filter(Boolean),
      grammar: {
        partOfSpeech: "",
        article: this.data.article,
        headlineInfo: "",
        briefHint: "",
        pluralForm: this.data.pluralForm,
        diminutiveForm: "",
        presentForm: this.data.presentForm,
        pastForm: this.data.pastForm,
        pastParticiple: this.data.pastParticiple,
        comparativeForm: "",
        superlativeForm: "",
        paradigm: [],
        notes: []
      }
    };

    if (this.data.mode === "edit") {
      echoknotStore.editWord(this.data.wordId, payload);
    } else {
      echoknotStore.addWord(payload);
    }

    wx.showToast({ title: this.data.mode === "edit" ? "已更新" : "已保存", icon: "success" });
    wx.redirectTo({ url: "/pages/dashboard/index" });
  }
});
