import core = require("@echoknot/core");

export const proficiencyOptions = [
  { value: "beginnerA2", label: "初级" },
  { value: "intermediateB1B2", label: "中级" },
  { value: "advancedC1", label: "高级" }
];

export const sentenceLimitOptions = [4, 5, 6, 7, 8];
export const previewCountOptions = [2, 3, 4, 5, 6];
export const collapsedCountOptions = [8, 10, 15, 20, 30];

export function languageLabel(language: string) {
  return (
    core.LEARNING_LANGUAGE_OPTIONS.find((item: { value: string; label: string }) => item.value === language)?.label ||
    language
  );
}

export function proficiencyLabel(value: string) {
  return proficiencyOptions.find((item) => item.value === value)?.label || "初级";
}

export function formatDate(timestamp: number) {
  if (!timestamp) return "";
  const date = new Date(timestamp);
  const month = date.getMonth() + 1;
  const day = date.getDate();
  const hour = String(date.getHours()).padStart(2, "0");
  const minute = String(date.getMinutes()).padStart(2, "0");
  return `${month}月${day}日 ${hour}:${minute}`;
}

export function relativeSyncLabel(snapshot: { syncStatus: string; syncMessage: string }) {
  if (snapshot.syncStatus === "syncing") return "正在同步";
  if (snapshot.syncStatus === "synced") return snapshot.syncMessage;
  if (snapshot.syncStatus === "error") return snapshot.syncMessage || "同步失败";
  if (snapshot.syncStatus === "offline") return "未连接云开发";
  return snapshot.syncMessage || "尚未同步";
}

export function dictionarySortKey(word: any) {
  const raw = String(word.word || "").trim();
  const grammar = word.grammar || (word.aiExpansion && word.aiExpansion.grammar) || {};
  const article = String(grammar.article || "").trim();
  if (!article) return raw;
  const prefix = `${article} `;
  if (raw.toLowerCase().startsWith(prefix.toLowerCase())) {
    return raw.slice(prefix.length);
  }
  return raw;
}

export function dictionarySectionTitle(word: any) {
  const folded = dictionarySortKey(word)
    .trim()
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toUpperCase();
  const first = folded.charAt(0);
  return /[A-Z]/.test(first) ? first : "#";
}

function compareWordsAlphabetically(lhs: any, rhs: any) {
  const wordOrder = dictionarySortKey(lhs).localeCompare(dictionarySortKey(rhs), undefined, {
    sensitivity: "base"
  });
  if (wordOrder !== 0) return wordOrder;
  const translationOrder = String(lhs.translation || "").localeCompare(String(rhs.translation || ""), undefined, {
    sensitivity: "base"
  });
  if (translationOrder !== 0) return translationOrder;
  return (rhs.createdAt || 0) - (lhs.createdAt || 0);
}

export function groupWords(words: any[], mode: "alphabet" | "language" | "anchor") {
  const groups: Record<string, any[]> = {};
  words.forEach((word) => {
    const key =
      mode === "language"
        ? languageLabel(word.language)
        : mode === "anchor"
          ? core.getAnchor(word)
          : dictionarySectionTitle(word);
    if (!groups[key]) groups[key] = [];
    groups[key].push(word);
  });
  const sortedKeys = Object.keys(groups).sort((lhs, rhs) => {
    if (mode === "alphabet") {
      if (lhs === "#") return 1;
      if (rhs === "#") return -1;
    }
    return lhs.localeCompare(rhs, undefined, { sensitivity: "base" });
  });
  return sortedKeys.map((key) => ({
    title: key,
    items: groups[key].slice().sort(compareWordsAlphabetically)
  }));
}
