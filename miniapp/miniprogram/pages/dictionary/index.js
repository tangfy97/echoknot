const core = require("../../lib/core");
const { echoknotStore } = require("../../services/store");
const { groupWords } = require("../../utils/view");

let unsubscribe = null;

function localizePartOfSpeech(word) {
  const raw =
    (word.grammar && word.grammar.partOfSpeech) ||
    (word.aiExpansion && word.aiExpansion.grammar && word.aiExpansion.grammar.partOfSpeech) ||
    "";
  const normalized = String(raw).trim().toLowerCase();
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

function displayArticle(word) {
  const article =
    (word.grammar && word.grammar.article) ||
    (word.aiExpansion && word.aiExpansion.grammar && word.aiExpansion.grammar.article) ||
    "";
  return String(article).trim();
}

function displayBareWord(word) {
  const rawWord = String(word.word || "").trim();
  const article = displayArticle(word);
  if (!article) return rawWord;
  const prefix = `${article} `;
  if (rawWord.toLowerCase().startsWith(prefix.toLowerCase())) {
    return rawWord.slice(prefix.length);
  }
  return rawWord;
}

function buildGroups(query, mode) {
  const filtered = echoknotStore.getSortedWords().filter((word) =>
    core.matchesSearchText(query, [word.word, word.translation, word.context, word.sampleUsage])
  );
  return groupWords(filtered, mode).map((group) => ({
    ...group,
    items: group.items.map((word) => ({
      ...word,
      displayPartOfSpeech: localizePartOfSpeech(word),
      displayArticle: displayArticle(word),
      displayWord: displayBareWord(word)
    }))
  }));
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
        groups: buildGroups(this.data.query, this.data.groupMode)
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
      groups: buildGroups(query, this.data.groupMode)
    });
  },

  onChangeGroupMode(event) {
    const groupMode = event.currentTarget.dataset.mode;
    this.setData({
      groupMode,
      groups: buildGroups(this.data.query, groupMode)
    });
  },

  onOpenWord(event) {
    const wordId = event.detail.id;
    if (!wordId) return;
    wx.navigateTo({ url: `/pages/word-detail/index?id=${wordId}` });
  },
});
