"use strict";

const cloud = require("wx-server-sdk");
const tcb = require("@cloudbase/node-sdk");

cloud.init({ env: cloud.DYNAMIC_CURRENT_ENV });

const env = process.env.TCB_ENV || process.env.SCF_NAMESPACE || cloud.DYNAMIC_CURRENT_ENV;
const app = tcb.init({ env });
const ai = app.ai();

const MODEL_PROVIDER = process.env.CLOUDBASE_AI_PROVIDER || "hunyuan-exp";
const FAST_MODEL_NAME = process.env.CLOUDBASE_AI_MODEL_FAST || process.env.CLOUDBASE_AI_MODEL || "hunyuan-turbos-latest";
const DETAIL_MODEL_NAME = process.env.CLOUDBASE_AI_MODEL_DETAIL || FAST_MODEL_NAME;
const ECHO_MODEL_NAME = process.env.CLOUDBASE_AI_MODEL_ECHO || FAST_MODEL_NAME;
const LEARNER_TRANSLATION_LANGUAGE = "Simplified Chinese";
function createError(code, message) {
  return { ok: false, error: { code, message } };
}

function extractJson(text) {
  const trimmed = String(text || "").trim();
  if (!trimmed) {
    throw new Error("模型返回为空");
  }

  if (trimmed.startsWith("{") && trimmed.endsWith("}")) {
    return JSON.parse(trimmed);
  }

  const start = trimmed.indexOf("{");
  const end = trimmed.lastIndexOf("}");
  if (start >= 0 && end > start) {
    return JSON.parse(trimmed.slice(start, end + 1));
  }

  throw new Error("模型没有返回合法 JSON");
}

function modelNameForAction(action) {
  switch (action) {
    case "expandWord":
      return DETAIL_MODEL_NAME;
    case "generateEcho":
      return ECHO_MODEL_NAME;
    case "autofill":
    default:
      return FAST_MODEL_NAME;
  }
}

async function generateText(prompt, options) {
  const action = options && options.action ? options.action : "autofill";
  const temperature = options && typeof options.temperature === "number" ? options.temperature : 0.4;
  const model = ai.createModel(MODEL_PROVIDER);
  const result = await model.generateText({
    model: modelNameForAction(action),
    temperature,
    messages: [{ role: "user", content: prompt }]
  });

  return result.text || "";
}

function proficiencyPrompt(level) {
  switch (level) {
    case "advancedC1":
      return "Level: CEFR C1 (Advanced). Use nuanced, natural language with richer vocabulary. Keep sample sentence around 15-28 words. Idiomatic phrasing is allowed when natural.";
    case "intermediateB1B2":
      return "Level: CEFR B1-B2 (Intermediate). Use natural daily language with moderate complexity. Keep sample sentence around 10-18 words. One subordinate clause is allowed.";
    default:
      return "Level: CEFR A2 (Beginner). Use short and clear everyday language. Keep sample sentence around 6-12 words. Avoid idioms and rare vocabulary.";
  }
}

function normalizeSentenceLimit(sentenceLimit) {
  const numericLimit = Number(sentenceLimit) || 5;
  return Math.max(5, Math.min(10, numericLimit));
}

function storyGuidance(proficiencyLevel, sentenceLimit) {
  const normalizedSentenceLimit = normalizeSentenceLimit(sentenceLimit);
  const sentenceConstraint = `Hard constraint: the story body must use at most ${normalizedSentenceLimit} sentences.`;

  switch (proficiencyLevel) {
    case "advancedC1":
      return `Write at CEFR C1 (Advanced): fluent style, nuanced expressions, complex structures where natural, target ${
        normalizedSentenceLimit * 12
      }-${normalizedSentenceLimit * 20} words. ${sentenceConstraint}`;
    case "intermediateB1B2":
      return `Write at CEFR B1-B2 (Intermediate): mostly common vocabulary with some varied structures, target ${
        normalizedSentenceLimit * 10
      }-${normalizedSentenceLimit * 16} words. ${sentenceConstraint}`;
    default:
      return `Write at CEFR A2 (Beginner): simple grammar, concrete words, short sentences, no uncommon idioms, target ${
        normalizedSentenceLimit * 8
      }-${normalizedSentenceLimit * 12} words. ${sentenceConstraint}`;
  }
}

function grammarOutputShapeDescription() {
  return "{\"partOfSpeech\":\"noun|verb|adjective|adverb|pronoun|preposition|conjunction|determiner|interjection|numeral|particle|phrase|other\",\"article\":\"\",\"headlineInfo\":\"\",\"briefHint\":\"\",\"pluralForm\":\"\",\"diminutiveForm\":\"\",\"presentForm\":\"\",\"pastForm\":\"\",\"pastParticiple\":\"\",\"comparativeForm\":\"\",\"superlativeForm\":\"\",\"paradigm\":[{\"label\":\"\",\"value\":\"\"}],\"notes\":[{\"label\":\"\",\"value\":\"\"}]}";
}

function detailTemplateGuidance(language) {
  switch (language) {
    case "English":
      return [
        "English profile:",
        "Use grammar.headlineInfo for a compact summary such as countable noun, uncountable noun, irregular verb, or phrasal verb.",
        "For nouns, include plural only when useful.",
        "For verbs, prefer 3-5 forms labeled base, 3rd singular, past, past participle, gerund when those forms help review.",
        "For adjectives, include comparative and superlative when useful or irregular.",
        "Use grammar.notes for short usage points such as preposition pattern, transitive/intransitive, or register."
      ].join("\n");
    case "Dutch":
      return [
        "Dutch profile:",
        "For nouns, include article de or het when known and use grammar.headlineInfo such as de noun or het noun.",
        "For nouns, prefer forms labeled singular, plural, diminutive. Also fill article, pluralForm, and diminutiveForm when known.",
        "For verbs, prefer infinitive, present singular, past, past participle. Also fill presentForm, pastForm, and pastParticiple when known.",
        "Use grammar.notes for separable verbs, fixed prepositions, or register."
      ].join("\n");
    case "German":
      return [
        "German profile:",
        "For nouns, include article der, die, or das when known and give plural when useful.",
        "For verbs, prefer infinitive, 3rd singular present, Prateritum, Partizip II.",
        "For adjectives, include comparative and superlative only when useful.",
        "Use grammar.headlineInfo for compact learner cues such as masculine noun or irregular verb.",
        "Use grammar.notes for case-governing prepositions, separable prefixes, or strong/weak notes only when important."
      ].join("\n");
    case "French":
      return [
        "French profile:",
        "For nouns, include article le, la, or l' when known and note masculine or feminine in grammar.headlineInfo.",
        "For verbs, prefer infinitive, present il/elle form, past participle, and one commonly reviewed past form if useful.",
        "For adjectives, include feminine and plural or comparative only when useful.",
        "Use grammar.notes for liaison-sensitive spelling, fixed prepositions, or register only when important."
      ].join("\n");
    case "Spanish":
      return [
        "Spanish profile:",
        "For nouns, include article el or la when known and include plural when useful.",
        "For verbs, prefer infinitive, present 3rd singular, preterite 3rd singular, past participle.",
        "For adjectives, include feminine and plural or comparative only when useful.",
        "Use grammar.headlineInfo for compact cues such as masculine noun or irregular verb.",
        "Use grammar.notes for ser/estar, reflexive use, or fixed prepositions only when needed."
      ].join("\n");
    case "Italian":
      return [
        "Italian profile:",
        "For nouns, include article when known and include plural when useful.",
        "For verbs, prefer infinitive, present 3rd singular, past participle, and one common past form if useful.",
        "For adjectives, include feminine or plural forms only when useful.",
        "Use grammar.notes for preposition patterns or register only when important."
      ].join("\n");
    case "Norwegian":
    case "Swedish":
      return [
        "Scandinavian profile:",
        "Use grammar.headlineInfo for concise learner cues such as common gender noun, neuter noun, or irregular verb.",
        "For nouns, include useful number or definiteness contrasts when they help review.",
        "For verbs, prefer infinitive, present, past, and participle or supine when useful.",
        "Use grammar.notes for fixed prepositions, definite forms, or register only when important."
      ].join("\n");
    case "Japanese":
      return [
        "Japanese profile:",
        "Do not force a European-style paradigm onto every word.",
        "Use grammar.headlineInfo for a short cue such as ichidan verb, godan verb, i-adjective, na-adjective, or common noun.",
        "For verbs and adjectives, use grammar.paradigm for 3-5 practical forms such as dictionary, polite, te-form, past, negative when useful.",
        "Use grammar.notes for kana reading, pitch/register, transitivity, or common particle pattern when helpful."
      ].join("\n");
    case "Chinese":
      return [
        "Chinese profile:",
        "Do not invent European-style conjugation.",
        "Keep grammar.paradigm empty unless a labeled written-form contrast is genuinely useful.",
        "Use grammar.headlineInfo for a compact cue such as measure-word noun, verb-object phrase, or set expression.",
        "Use grammar.notes with learner-facing labels such as Simplified, Traditional, Pinyin, Zhuyin, Classifier, Pattern, Register, or Aspect when known.",
        "Always include both Simplified and Traditional forms when useful, and include both Pinyin and Zhuyin.",
        "Put any broad learner explanation into grammar.briefHint as one short sentence."
      ].join("\n");
    case "Korean":
      return [
        "Korean profile:",
        "Do not force a full European-style conjugation table for every word.",
        "Use grammar.headlineInfo for compact cues such as dictionary verb, adjective, noun, or set phrase.",
        "For verbs and adjectives, use grammar.paradigm for practical forms such as dictionary, polite present, past, or connective form when useful.",
        "Use grammar.notes for romanization, honorific/register, or particle pattern when helpful."
      ].join("\n");
    default:
      return [
        "This language does not have a specialized grammar profile in the app yet.",
        "Keep grammar very light.",
        "If confident, set partOfSpeech and grammar.headlineInfo.",
        "Prefer grammar.briefHint as one short learner-friendly sentence.",
        "Only use grammar.paradigm or grammar.notes when there is one especially useful detail."
      ].join("\n");
  }
}

function briefHintGuidance(learnerTranslationLanguage) {
  return `grammar.briefHint must read like a language tutor coaching a student on usage in ${learnerTranslationLanguage}: use a few words or at most one short sentence, focus on how or when the word is used, not a dictionary definition.`;
}

function createAutofillPrompt({ word, targetLanguage, proficiencyLevel }) {
  const learnerTranslationLanguage = LEARNER_TRANSLATION_LANGUAGE;
  return [
    `The learner studies ${targetLanguage} and wants explanations in ${learnerTranslationLanguage}. Return valid JSON only.`,
    proficiencyPrompt(proficiencyLevel),
    detailTemplateGuidance(targetLanguage),
    `Word: "${word}"`,
    "This is the fast autofill step for a form. Prioritize speed.",
    "Tasks:",
    `1) Provide the best ${learnerTranslationLanguage} translation for this word.`,
    `2) Write a natural sentence in ${targetLanguage} that a native speaker would actually say using this word.`,
    `3) Translate that sentence into ${learnerTranslationLanguage}.`,
    `4) Fill only the essential grammar fields needed for quick review. Write grammar.headlineInfo and grammar.briefHint in ${learnerTranslationLanguage}.`,
    `4a) ${briefHintGuidance(learnerTranslationLanguage)}`,
    `5) Do not generate etymology, synonyms, grammar.paradigm, or grammar.notes in this fast step. Leave those empty.`,
    `6) If ${targetLanguage} is not one of the specialized grammar languages, keep grammar extremely brief and rely on grammar.briefHint.`,
    `Output shape: {"translation":"","sampleUsage":"","sampleUsageTranslation":"","grammar":${grammarOutputShapeDescription()}}`
  ].join("\n");
}

function createExpandPrompt({ word, targetLanguage }) {
  return [
    `Provide linguistic context for "${word}" in ${targetLanguage}. Return JSON only.`,
    detailTemplateGuidance(targetLanguage),
    "Give one natural example sentence, 2-4 short example clauses or collocations, concise etymology, up to 6 synonyms, and grammar.",
    "Write grammar.headlineInfo and grammar.briefHint in concise learner-facing wording. Use short labels for grammar.paradigm and grammar.notes.",
    briefHintGuidance("the learner's explanation language"),
    `Grammar shape: ${grammarOutputShapeDescription()}. Output shape: {"exampleSentence":"","exampleClauses":[],"etymology":"","synonyms":[],"grammar":{...}}. Leave irrelevant string fields empty.`
  ].join("\n");
}

function createEchoPrompt({ words, targetLanguage, proficiencyLevel, sentenceLimit }) {
  const learnerTranslationLanguage = LEARNER_TRANSLATION_LANGUAGE;
  const normalizedSentenceLimit = normalizeSentenceLimit(sentenceLimit);
  const wordList = words.map((item) => item.word).join(", ");
  return [
    `Write a short, natural story in ${targetLanguage} using these words naturally: ${wordList}.`,
    storyGuidance(proficiencyLevel, normalizedSentenceLimit),
    `Use no more than ${normalizedSentenceLimit} sentences in the story body.`,
    `After the story, add a ${learnerTranslationLanguage} translation under a heading 'Translation:'.`
  ].join("\n");
}

exports.main = async (event) => {
  try {
    const action = event && event.action;
    if (!action) {
      return createError("INVALID_ACTION", "缺少 action 参数");
    }

    if (action === "autofill") {
      const text = await generateText(createAutofillPrompt(event), { action });
      return { ok: true, data: extractJson(text) };
    }

    if (action === "expandWord") {
      const text = await generateText(createExpandPrompt(event), { action });
      return { ok: true, data: extractJson(text) };
    }

    if (action === "generateEcho") {
      const text = await generateText(createEchoPrompt(event), { action, temperature: 0.6 });
      return { ok: true, data: { story: text.trim() } };
    }

    return createError("INVALID_ACTION", `不支持的 action: ${action}`);
  } catch (error) {
    return createError("AI_FAILED", error instanceof Error ? error.message : "AI 调用失败");
  }
};
