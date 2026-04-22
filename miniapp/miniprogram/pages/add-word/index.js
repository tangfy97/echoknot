const core = require("../../lib/core");
const { echoknotStore } = require("../../services/store");

const quickHints = ["通勤路上", "上班开会", "刷视频时", "和朋友聊天", "上课时", "旅行途中"];

let unsubscribe = null;

function languageLabel(language) {
  const match = core.LEARNING_LANGUAGE_OPTIONS.find((item) => item.value === language);
  return match ? match.label : "英语";
}

function buildGrammarUi(language) {
  const profile = core.getLanguageGrammarProfile(language);
  const fieldMap = {};
  (profile.fields || []).forEach((field) => {
    fieldMap[field.key] = field;
  });

  return {
    profile,
    targetLanguageLabel: languageLabel(language),
    showArticle: Boolean(profile.article),
    articleLabel: profile.article ? profile.article.label : "冠词",
    articlePlaceholder: profile.article ? profile.article.placeholder : "",
    showPlural: Boolean(fieldMap.pluralForm),
    pluralLabel: fieldMap.pluralForm ? fieldMap.pluralForm.label : "复数",
    pluralPlaceholder: fieldMap.pluralForm ? fieldMap.pluralForm.placeholder : "",
    showDiminutive: Boolean(fieldMap.diminutiveForm),
    diminutiveLabel: fieldMap.diminutiveForm ? fieldMap.diminutiveForm.label : "小词",
    diminutivePlaceholder: fieldMap.diminutiveForm ? fieldMap.diminutiveForm.placeholder : "",
    showPresent: Boolean(fieldMap.presentForm),
    presentLabel: fieldMap.presentForm ? fieldMap.presentForm.label : "现在时",
    presentPlaceholder: fieldMap.presentForm ? fieldMap.presentForm.placeholder : "",
    showPast: Boolean(fieldMap.pastForm),
    pastLabel: fieldMap.pastForm ? fieldMap.pastForm.label : "过去式",
    pastPlaceholder: fieldMap.pastForm ? fieldMap.pastForm.placeholder : "",
    showPastParticiple: Boolean(fieldMap.pastParticiple),
    pastParticipleLabel: fieldMap.pastParticiple ? fieldMap.pastParticiple.label : "过去分词",
    pastParticiplePlaceholder: fieldMap.pastParticiple ? fieldMap.pastParticiple.placeholder : "",
    showComparative: Boolean(fieldMap.comparativeForm),
    comparativeLabel: fieldMap.comparativeForm ? fieldMap.comparativeForm.label : "比较级",
    comparativePlaceholder: fieldMap.comparativeForm ? fieldMap.comparativeForm.placeholder : "",
    showSuperlative: Boolean(fieldMap.superlativeForm),
    superlativeLabel: fieldMap.superlativeForm ? fieldMap.superlativeForm.label : "最高级",
    superlativePlaceholder: fieldMap.superlativeForm ? fieldMap.superlativeForm.placeholder : ""
  };
}

Page({
  data: {
    mode: "create",
    wordId: "",
    targetLanguage: "English",
    targetLanguageLabel: "英语",
    grammarProfile: core.getLanguageGrammarProfile("English"),
    grammarUi: buildGrammarUi("English"),
    word: "",
    translation: "",
    sampleUsage: "",
    sampleUsageTranslation: "",
    context: "",
    tagsText: "",
    partOfSpeech: "",
    headlineInfo: "",
    briefHint: "",
    article: "",
    pluralForm: "",
    diminutiveForm: "",
    presentForm: "",
    pastForm: "",
    pastParticiple: "",
    comparativeForm: "",
    superlativeForm: "",
    paradigmItems: [],
    notesItems: [],
    isAutoFilling: false,
    quickHints
  },

  onLoad(options) {
    const wordId = options && options.id ? options.id : "";
    unsubscribe = echoknotStore.subscribe((snapshot) => {
      const word = echoknotStore.getWord(wordId);
      const activeLanguage = word && word.language ? word.language : snapshot.state.settings.targetLanguage;
      const grammarUi = buildGrammarUi(activeLanguage);
      const baseData = {
        targetLanguage: activeLanguage,
        targetLanguageLabel: grammarUi.targetLanguageLabel,
        grammarProfile: grammarUi.profile,
        grammarUi
      };

      if (!wordId || !word) {
        this.setData(baseData);
        return;
      }

      this.setData({
        ...baseData,
        mode: "edit",
        wordId,
        word: word.word,
        translation: word.translation,
        sampleUsage: word.sampleUsage,
        sampleUsageTranslation: word.sampleUsageTranslation,
        context: word.context,
        tagsText: word.tags.join("、"),
        partOfSpeech: word.grammar && word.grammar.partOfSpeech ? word.grammar.partOfSpeech : "",
        headlineInfo: word.grammar && word.grammar.headlineInfo ? word.grammar.headlineInfo : "",
        briefHint: word.grammar && word.grammar.briefHint ? word.grammar.briefHint : "",
        article: word.grammar && word.grammar.article ? word.grammar.article : "",
        pluralForm: word.grammar && word.grammar.pluralForm ? word.grammar.pluralForm : "",
        diminutiveForm: word.grammar && word.grammar.diminutiveForm ? word.grammar.diminutiveForm : "",
        presentForm: word.grammar && word.grammar.presentForm ? word.grammar.presentForm : "",
        pastForm: word.grammar && word.grammar.pastForm ? word.grammar.pastForm : "",
        pastParticiple: word.grammar && word.grammar.pastParticiple ? word.grammar.pastParticiple : "",
        comparativeForm: word.grammar && word.grammar.comparativeForm ? word.grammar.comparativeForm : "",
        superlativeForm: word.grammar && word.grammar.superlativeForm ? word.grammar.superlativeForm : "",
        paradigmItems: word.grammar && Array.isArray(word.grammar.paradigm) ? word.grammar.paradigm : [],
        notesItems: word.grammar && Array.isArray(word.grammar.notes) ? word.grammar.notes : []
      });
    });
  },

  onUnload() {
    if (unsubscribe) unsubscribe();
  },

  onInputField(event) {
    const field = event.currentTarget.dataset.field;
    this.setData({ [field]: event.detail.value });
  },

  onApplyHint(event) {
    const hint = event.currentTarget.dataset.hint;
    const current = String(this.data.context || "").trim();
    this.setData({
      context: current ? `${current}，${hint}` : hint
    });
  },

  onAutoFill() {
    if (this.data.isAutoFilling) return;
    this.setData({ isAutoFilling: true });
    wx.showLoading({ title: "正在补全" });

    echoknotStore.autoFillWord(this.data.word).then((data) => {
      const grammar = data.grammar || {};
      this.setData({
        translation: data.translation || "",
        sampleUsage: data.sampleUsage || "",
        sampleUsageTranslation: data.sampleUsageTranslation || "",
        partOfSpeech: grammar.partOfSpeech || "",
        headlineInfo: grammar.headlineInfo || "",
        briefHint: grammar.briefHint || "",
        article: grammar.article || "",
        pluralForm: grammar.pluralForm || "",
        diminutiveForm: grammar.diminutiveForm || "",
        presentForm: grammar.presentForm || "",
        pastForm: grammar.pastForm || "",
        pastParticiple: grammar.pastParticiple || "",
        comparativeForm: grammar.comparativeForm || "",
        superlativeForm: grammar.superlativeForm || "",
        paradigmItems: Array.isArray(grammar.paradigm) ? grammar.paradigm : [],
        notesItems: Array.isArray(grammar.notes) ? grammar.notes : []
      });
    }).catch((error) => {
      wx.showToast({
        title: error && error.message ? error.message : "自动补全失败",
        icon: "none"
      });
    }).finally(() => {
      wx.hideLoading();
      this.setData({ isAutoFilling: false });
    });
  },

  onSave() {
    if (!String(this.data.word || "").trim() || !String(this.data.translation || "").trim()) {
      wx.showToast({ title: "词语和释义不能为空", icon: "none" });
      return;
    }

    const payload = {
      word: this.data.word,
      translation: this.data.translation,
      sampleUsage: this.data.sampleUsage,
      sampleUsageTranslation: this.data.sampleUsageTranslation,
      context: this.data.context,
      language: this.data.targetLanguage || echoknotStore.getSnapshot().state.settings.targetLanguage,
      tags: String(this.data.tagsText || "")
        .split(/[、,，]/)
        .map((item) => item.trim())
        .filter(Boolean),
      grammar: {
        partOfSpeech: this.data.partOfSpeech,
        article: this.data.article,
        headlineInfo: this.data.headlineInfo,
        briefHint: this.data.briefHint,
        pluralForm: this.data.pluralForm,
        diminutiveForm: this.data.diminutiveForm,
        presentForm: this.data.presentForm,
        pastForm: this.data.pastForm,
        pastParticiple: this.data.pastParticiple,
        comparativeForm: this.data.comparativeForm,
        superlativeForm: this.data.superlativeForm,
        paradigm: Array.isArray(this.data.paradigmItems) ? this.data.paradigmItems : [],
        notes: Array.isArray(this.data.notesItems) ? this.data.notesItems : []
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
