const core = require("../../lib/core");
const { echoknotStore } = require("../../services/store");

let unsubscribe = null;

function normalizeText(value) {
  return typeof value === "string" && value.trim() ? value.trim() : "";
}

function hasChinese(text) {
  return /[\u3400-\u9fff]/.test(String(text || ""));
}

function languageLabel(language) {
  const match = core.LEARNING_LANGUAGE_OPTIONS.find((item) => item.value === language);
  return match ? match.label : "英语";
}

function localizePartOfSpeech(value) {
  const normalized = normalizeText(value).toLowerCase();
  const map = {
    noun: "名词",
    verb: "动词",
    adjective: "形容词",
    adverb: "副词",
    pronoun: "代词",
    preposition: "介词",
    conjunction: "连词",
    determiner: "限定词",
    interjection: "感叹词",
    numeral: "数词",
    particle: "助词",
    phrase: "短语",
    expression: "短语",
    other: "其他"
  };
  return map[normalized] || "";
}

function sanitizeHeadlineInfo(value) {
  const text = normalizeText(value);
  if (!text) return "";
  return hasChinese(text) ? text : "";
}

function mergeGrammar(primary, fallback) {
  const base = fallback ? core.normalizeGrammar(fallback) : undefined;
  const next = primary ? core.normalizeGrammar(primary) : undefined;
  if (!base && !next) return undefined;
  const merged = core.createEmptyGrammar();
  const sources = [base || {}, next || {}];

  sources.forEach((source) => {
    Object.keys(merged).forEach((key) => {
      if (Array.isArray(merged[key])) {
        if (Array.isArray(source[key]) && source[key].length) {
          merged[key] = source[key];
        }
        return;
      }
      if (typeof source[key] === "string" && source[key].trim()) {
        merged[key] = source[key].trim();
      }
    });
  });

  return core.normalizeGrammar(merged);
}

function buildGrammarRows(language, grammar) {
  if (!grammar) return [];
  const profile = core.getLanguageGrammarProfile(language);
  const rows = [];

  if (profile.article && normalizeText(grammar.article)) {
    rows.push({ label: profile.article.label, value: grammar.article });
  }

  (profile.fields || []).forEach((field) => {
    const value = normalizeText(grammar[field.key]);
    if (value) {
      rows.push({ label: field.label, value });
    }
  });

  if (Array.isArray(grammar.paradigm)) {
    grammar.paradigm.forEach((item) => {
      if (item && normalizeText(item.label) && normalizeText(item.value)) {
        rows.push({ label: item.label, value: item.value });
      }
    });
  }

  return rows;
}

function buildNoteRows(grammar) {
  if (!grammar || !Array.isArray(grammar.notes)) return [];
  return grammar.notes
    .filter((item) => item && normalizeText(item.label) && normalizeText(item.value))
    .map((item) => ({ label: item.label, value: item.value }));
}

function renderWord(word, busy) {
  if (!word) {
    return {
      exists: false,
      busy,
      title: "",
      translation: "",
      languageLabel: "",
      headlineInfo: "",
      partOfSpeech: "",
      briefHint: "",
      sampleUsage: "",
      sampleUsageTranslation: "",
      context: "",
      createdAtLabel: "",
      tags: [],
      grammarRows: [],
      noteRows: [],
      synonyms: [],
      exampleClauses: [],
      etymology: ""
    };
  }

  const effectiveGrammar = mergeGrammar(word.grammar, word.aiExpansion && word.aiExpansion.grammar);
  return {
    exists: true,
    busy,
    id: word.id,
    title: word.word,
    translation: word.translation,
    languageLabel: languageLabel(word.language),
    headlineInfo: sanitizeHeadlineInfo(effectiveGrammar && effectiveGrammar.headlineInfo),
    partOfSpeech: localizePartOfSpeech(effectiveGrammar && effectiveGrammar.partOfSpeech),
    briefHint: normalizeText(effectiveGrammar && effectiveGrammar.briefHint),
    sampleUsage: normalizeText(word.sampleUsage) || normalizeText(word.aiExpansion && word.aiExpansion.exampleSentence),
    sampleUsageTranslation: normalizeText(word.sampleUsageTranslation),
    context: normalizeText(word.context),
    createdAtLabel: new Date(word.createdAt).toLocaleString("zh-CN", { hour12: false }),
    tags: Array.isArray(word.tags) ? word.tags : [],
    grammarRows: buildGrammarRows(word.language, effectiveGrammar),
    noteRows: buildNoteRows(effectiveGrammar),
    synonyms:
      word.aiExpansion && Array.isArray(word.aiExpansion.synonyms)
        ? word.aiExpansion.synonyms.filter((item) => normalizeText(item))
        : [],
    exampleClauses:
      word.aiExpansion && Array.isArray(word.aiExpansion.exampleClauses)
        ? word.aiExpansion.exampleClauses.filter((item) => normalizeText(item))
        : [],
    etymology: normalizeText(word.aiExpansion && word.aiExpansion.etymology)
  };
}

Page({
  data: {
    wordId: "",
    exists: false,
    busy: false,
    title: "",
    translation: "",
    languageLabel: "",
    headlineInfo: "",
    partOfSpeech: "",
    briefHint: "",
    sampleUsage: "",
    sampleUsageTranslation: "",
    context: "",
    createdAtLabel: "",
    tags: [],
    grammarRows: [],
    noteRows: [],
    synonyms: [],
    exampleClauses: [],
    etymology: ""
  },

  onLoad(options) {
    const wordId = options && options.id ? options.id : "";
    this.setData({ wordId });
    unsubscribe = echoknotStore.subscribe(() => {
      const word = echoknotStore.getWord(wordId);
      this.setData(renderWord(word, this.data.busy));
    });
  },

  onUnload() {
    if (unsubscribe) unsubscribe();
  },

  onEdit() {
    if (!this.data.wordId) return;
    wx.redirectTo({ url: `/pages/add-word/index?id=${this.data.wordId}` });
  },

  onDelete() {
    if (!this.data.wordId) return;
    wx.showModal({
      title: "删除词结",
      content: "删除后不可恢复，确认继续吗？",
      success: (res) => {
        if (res.confirm) {
          echoknotStore.deleteWord(this.data.wordId);
          wx.redirectTo({ url: "/pages/dictionary/index" });
        }
      }
    });
  },

  onRefreshAI() {
    const word = echoknotStore.getWord(this.data.wordId);
    if (!word || this.data.busy) return;
    wx.showModal({
      title: "AI 深度补充",
      content: "将补充近义词、搭配、词源和更完整的语法信息，通常会比快速补全更慢。",
      confirmText: "开始补充",
      success: (res) => {
        if (!res.confirm) return;

        this.setData({ busy: true });
        wx.showLoading({ title: "正在补充" });

        echoknotStore.expandWord(word.word, word.language).then((result) => {
          const mergedGrammar = mergeGrammar(word.grammar, result.grammar);
          echoknotStore.editWord(word.id, {
            grammar: mergedGrammar,
            aiExpansion: {
              ...(word.aiExpansion || {}),
              ...result
            }
          });
          wx.showToast({ title: "已补充", icon: "success" });
        }).catch((error) => {
          wx.showToast({
            title: error && error.message ? error.message : "补充失败",
            icon: "none"
          });
        }).finally(() => {
          wx.hideLoading();
          this.setData({ busy: false });
          const nextWord = echoknotStore.getWord(this.data.wordId);
          this.setData(renderWord(nextWord, false));
        });
      }
    });
  }
});
