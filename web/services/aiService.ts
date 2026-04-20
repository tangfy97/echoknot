import { AppProficiencyLevel, WordEntry, WordGrammarInfo } from "../types";

export type AIErrorCode = "QUOTA_EXCEEDED" | "MISCONFIGURED" | "UPSTREAM";

export class AIServiceError extends Error {
  code: AIErrorCode;

  constructor(code: AIErrorCode, message: string) {
    super(message);
    this.name = "AIServiceError";
    this.code = code;
  }
}

type OpenAICompatibleResponse = {
  error?: { message?: string; type?: string; code?: string | number };
  choices?: Array<{ message?: { content?: string } }>;
};

const extractJsonObject = (text: string): string => {
  const trimmed = text.trim();
  if (trimmed.startsWith("{") && trimmed.endsWith("}")) {
    return trimmed;
  }

  const start = trimmed.indexOf("{");
  const end = trimmed.lastIndexOf("}");
  if (start >= 0 && end > start) {
    return trimmed.slice(start, end + 1);
  }

  throw new AIServiceError("UPSTREAM", "Model did not return valid JSON.");
};

const callQwen = async (
  prompt: string,
  options?: { jsonMode?: boolean; temperature?: number }
): Promise<string> => {
  try {
    const response = await fetch("/api/ai/chat", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        prompt,
        temperature: options?.temperature ?? 0.4,
        jsonMode: options?.jsonMode ?? false,
      }),
    });

    const data = (await response.json()) as OpenAICompatibleResponse;
    if (!response.ok || data.error) {
      const message = data.error?.message || `Qwen request failed (${response.status})`;
      const type = data.error?.type ? `${data.error.type} ` : "";
      throw new AIServiceError("UPSTREAM", `${type}${message}`.trim());
    }

    const text = data.choices?.[0]?.message?.content?.trim() || "";
    if (!text) {
      throw new AIServiceError("UPSTREAM", "Qwen returned an empty response.");
    }

    return text;
  } catch (error) {
    if (error instanceof AIServiceError) throw error;
    if (error instanceof TypeError && error.message.toLowerCase().includes("failed to fetch")) {
      throw new AIServiceError(
        "UPSTREAM",
        "Network request blocked. Check internet access, blockers, and whether browser-to-Qwen requests are allowed in your environment."
      );
    }
    throw error;
  }
};

const toAIServiceError = (error: unknown): AIServiceError => {
  if (error instanceof AIServiceError) {
    const normalized = error.message.toLowerCase();
    if (
      normalized.includes("rate limit") ||
      normalized.includes("quota") ||
      normalized.includes("too many requests") ||
      normalized.includes("429")
    ) {
      return new AIServiceError(
        "QUOTA_EXCEEDED",
        "Qwen rate/quota limit reached. AI actions are temporarily disabled. Wait for reset or adjust your plan."
      );
    }
    return error;
  }

  const message = error instanceof Error ? error.message : String(error);
  const normalized = message.toLowerCase();
  if (
    normalized.includes("rate limit") ||
    normalized.includes("quota") ||
    normalized.includes("too many requests") ||
    normalized.includes("429")
  ) {
    return new AIServiceError(
      "QUOTA_EXCEEDED",
      "Qwen rate/quota limit reached. AI actions are temporarily disabled. Wait for reset or adjust your plan."
    );
  }

  return new AIServiceError("UPSTREAM", message || "Unknown AI service error.");
};

const proficiencyPrompt = (level: AppProficiencyLevel): string => {
  switch (level) {
    case "beginnerA2":
      return "Keep vocabulary and sentence structure clear, short, and beginner-friendly at CEFR A2.";
    case "intermediateB1B2":
      return "Use natural everyday language at an intermediate CEFR B1-B2 level.";
    case "advancedC1":
      return "Use more nuanced, expressive language at an advanced CEFR C1 level.";
  }
};

export const isQuotaExceededError = (error: unknown): boolean => {
  return error instanceof AIServiceError && error.code === "QUOTA_EXCEEDED";
};

export interface AutoFillResult {
  translation: string;
  sampleUsage: string;
  sampleUsageTranslation: string;
  etymology: string;
  synonyms: string[];
  grammar?: WordGrammarInfo;
}

export const autoFillWord = async (
  word: string,
  targetLanguage: string,
  proficiencyLevel: AppProficiencyLevel
): Promise<AutoFillResult> => {
  try {
    const text = await callQwen(
      `The learner studies ${targetLanguage}. ${proficiencyPrompt(proficiencyLevel)} Return valid JSON only.\n` +
        `Word: "${word}"\n` +
        "Tasks:\n" +
        "1) Provide the best English translation for this word.\n" +
        `2) Write a natural sentence in ${targetLanguage} that a native speaker would actually say using this word.\n` +
        "3) Translate that sentence into English.\n" +
        "4) Give concise etymology (or 'Unknown').\n" +
        "5) Give up to 6 close synonyms in the target language.\n" +
        "6) Add lightweight grammar details when useful, including partOfSpeech, article, pluralForm, presentForm, pastForm, pastParticiple, briefHint.\n" +
        'Output shape: {"translation":"","sampleUsage":"","sampleUsageTranslation":"","etymology":"","synonyms":[],"grammar":{"partOfSpeech":"","article":"","headlineInfo":"","briefHint":"","pluralForm":"","diminutiveForm":"","presentForm":"","pastForm":"","pastParticiple":"","comparativeForm":"","superlativeForm":"","paradigm":[],"notes":[]}}',
      { jsonMode: true }
    );

    return JSON.parse(extractJsonObject(text));
  } catch (error) {
    throw toAIServiceError(error);
  }
};

export const expandWord = async (
  word: string,
  language: string,
  proficiencyLevel: AppProficiencyLevel
): Promise<{
  exampleSentence: string;
  etymology: string;
  synonyms: string[];
  grammar?: WordGrammarInfo;
  exampleClauses?: string[];
}> => {
  try {
    const text = await callQwen(
      `Provide linguistic context for "${word}" in ${language}. ${proficiencyPrompt(proficiencyLevel)} ` +
        "Return JSON only with keys: exampleSentence, etymology, synonyms, grammar, exampleClauses. " +
        "Grammar may include partOfSpeech, article, headlineInfo, briefHint, pluralForm, presentForm, pastForm, pastParticiple.",
      { jsonMode: true }
    );
    return JSON.parse(extractJsonObject(text));
  } catch (error) {
    throw toAIServiceError(error);
  }
};

export const generateEchoStory = async (
  words: WordEntry[],
  targetLanguage: string,
  proficiencyLevel: AppProficiencyLevel,
  sentenceLimit: number
): Promise<string> => {
  try {
    const wordList = words.map((w) => w.word).join(", ");
    return await callQwen(
      `Write a short, natural story in ${targetLanguage} using these words naturally: ${wordList}. ` +
        `${proficiencyPrompt(proficiencyLevel)} Limit the story to about ${sentenceLimit} sentences, keep it cohesive, and then add an English translation under a heading 'English:'.`,
      { temperature: 0.6 }
    );
  } catch (error) {
    throw toAIServiceError(error);
  }
};
