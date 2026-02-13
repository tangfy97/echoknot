import { WordEntry } from "../types";

export type AIErrorCode = "QUOTA_EXCEEDED" | "MISCONFIGURED" | "UPSTREAM";

export class AIServiceError extends Error {
  code: AIErrorCode;

  constructor(code: AIErrorCode, message: string) {
    super(message);
    this.name = "AIServiceError";
    this.code = code;
  }
}

const getApiKey = () => {
  const apiKey = import.meta.env.VITE_GROQ_API_KEY?.trim();
  if (!apiKey) {
    throw new AIServiceError(
      "MISCONFIGURED",
      "Missing VITE_GROQ_API_KEY. AI features are unavailable until it is configured."
    );
  }
  return apiKey;
};

const GROQ_MODEL = import.meta.env.VITE_GROQ_MODEL?.trim() || "llama-3.1-8b-instant";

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

  throw new Error("Model did not return valid JSON.");
};

const callGroq = async (
  prompt: string,
  options?: { jsonMode?: boolean; temperature?: number }
): Promise<string> => {
  const apiKey = getApiKey();

  try {
    const response = await fetch("https://api.groq.com/openai/v1/chat/completions", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${apiKey}`,
      },
      body: JSON.stringify({
        model: GROQ_MODEL,
        messages: [{ role: "user", content: prompt }],
        temperature: options?.temperature ?? 0.4,
        response_format: options?.jsonMode ? { type: "json_object" } : undefined,
      }),
    });

    const data = (await response.json()) as {
      error?: { message?: string; type?: string; code?: string | number };
      choices?: Array<{ message?: { content?: string } }>;
    };

    if (!response.ok || data.error) {
      const message = data.error?.message || `Groq request failed (${response.status})`;
      const type = data.error?.type ? `${data.error.type} ` : "";
      throw new Error(`${type}${message}`.trim());
    }

    const text = data.choices?.[0]?.message?.content?.trim() || "";
    if (!text) {
      throw new Error("Groq returned an empty response.");
    }

    return text;
  } catch (error) {
    if (error instanceof TypeError && error.message.toLowerCase().includes("failed to fetch")) {
      throw new AIServiceError(
        "UPSTREAM",
        "Network request blocked. Check internet access, blockers, and whether browser-to-Groq requests are allowed in your environment."
      );
    }
    throw error;
  }
};

const toAIServiceError = (error: unknown): AIServiceError => {
  if (error instanceof AIServiceError) return error;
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
      "Groq rate/quota limit reached. AI actions are temporarily disabled. Wait for reset or adjust your plan."
    );
  }

  return new AIServiceError("UPSTREAM", message || "Unknown AI service error.");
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
}

export const autoFillWord = async (word: string, targetLanguage: string): Promise<AutoFillResult> => {
  try {
    const text = await callGroq(
      `The learner studies ${targetLanguage}. Return valid JSON only.\n` +
        `Word: "${word}"\n` +
        "Tasks:\n" +
        "1) Provide the best English translation for this word.\n" +
        `2) Write a natural sentence in ${targetLanguage} that a native speaker would actually say using this word.\n` +
        "3) Translate that sentence into English.\n" +
        "4) Give concise etymology (or 'Unknown').\n" +
        "5) Give up to 6 close synonyms in the target language.\n" +
        'Output shape: {"translation":"","sampleUsage":"","sampleUsageTranslation":"","etymology":"","synonyms":[]}',
      { jsonMode: true }
    );

    return JSON.parse(extractJsonObject(text));
  } catch (error) {
    throw toAIServiceError(error);
  }
};

export const expandWord = async (word: string, language: string): Promise<{
  exampleSentence: string;
  etymology: string;
  synonyms: string[];
}> => {
  try {
    const text = await callGroq(
      `Provide linguistic context for "${word}" in ${language}. Return JSON only with keys: ` +
        "exampleSentence, etymology, synonyms.",
      { jsonMode: true }
    );
    return JSON.parse(extractJsonObject(text));
  } catch (error) {
    throw toAIServiceError(error);
  }
};

export const generateEchoStory = async (words: WordEntry[], targetLanguage: string): Promise<string> => {
  try {
    const wordList = words.map((w) => w.word).join(", ");
    return await callGroq(
      `Write a short, natural story in ${targetLanguage} (max 150 words) using these words naturally: ${wordList}. ` +
        "After the story, add an English translation under a heading 'English:'.",
      { temperature: 0.6 }
    );
  } catch (error) {
    throw toAIServiceError(error);
  }
};
