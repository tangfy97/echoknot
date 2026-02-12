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
  const apiKey = import.meta.env.VITE_GEMINI_API_KEY?.trim();
  if (!apiKey) {
    throw new AIServiceError(
      "MISCONFIGURED",
      "Missing VITE_GEMINI_API_KEY. AI features are unavailable until it is configured."
    );
  }
  return apiKey;
};

const GEMINI_MODEL = "gemini-2.5-flash";

const callGemini = async (prompt: string, responseMimeType?: "application/json") => {
  const apiKey = getApiKey();
  const url =
    `https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_MODEL}:generateContent` +
    `?key=${encodeURIComponent(apiKey)}`;

  try {
    const response = await fetch(url, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        contents: [{ role: "user", parts: [{ text: prompt }] }],
        generationConfig: responseMimeType ? { responseMimeType } : undefined,
      }),
    });

    const data = (await response.json()) as {
      error?: { code?: number; status?: string; message?: string };
      candidates?: Array<{
        content?: { parts?: Array<{ text?: string }> };
      }>;
    };

    if (!response.ok || data.error) {
      const status = data.error?.status || "";
      const code = data.error?.code || response.status;
      const message = data.error?.message || `Gemini request failed (${code})`;
      throw new Error(`${status} ${message}`.trim());
    }

    const text =
      data.candidates?.[0]?.content?.parts?.map((p) => p.text || "").join("").trim() || "";
    if (!text) {
      throw new Error("Gemini returned an empty response.");
    }
    return text;
  } catch (error) {
    if (error instanceof TypeError && error.message.toLowerCase().includes("failed to fetch")) {
      throw new AIServiceError(
        "UPSTREAM",
        "Network request blocked. Check internet access, ad-blockers, and API key referrer restrictions."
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
    normalized.includes("resource_exhausted") ||
    normalized.includes("quota") ||
    normalized.includes("429")
  ) {
    return new AIServiceError(
      "QUOTA_EXCEEDED",
      "Gemini quota reached. AI actions are temporarily disabled. Add billing or wait for quota reset."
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
    const text = await callGemini(
      `The learner studies ${targetLanguage}. Return valid JSON only.\n` +
        `Word: "${word}"\n` +
        "Tasks:\n" +
        "1) Provide the best English translation for this word.\n" +
        `2) Write a natural sentence in ${targetLanguage} that a native speaker would actually say using this word.\n` +
        "3) Translate that sentence into English.\n" +
        "4) Give concise etymology (or 'Unknown').\n" +
        "5) Give up to 6 close synonyms in the target language.\n" +
        'Output shape: {"translation":"","sampleUsage":"","sampleUsageTranslation":"","etymology":"","synonyms":[]}',
      "application/json"
    );

    return JSON.parse(text);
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
    const text = await callGemini(
      `Provide linguistic context for "${word}" in ${language}. Return JSON only with keys: ` +
        "exampleSentence, etymology, synonyms.",
      "application/json"
    );
    return JSON.parse(text);
  } catch (error) {
    throw toAIServiceError(error);
  }
};

export const generateEchoStory = async (words: WordEntry[], targetLanguage: string): Promise<string> => {
  try {
    const wordList = words.map((w) => w.word).join(", ");
    return await callGemini(
      `Write a short, natural story in ${targetLanguage} (max 150 words) using these words naturally: ${wordList}. ` +
        "After the story, add an English translation under a heading 'English:'."
    );
  } catch (error) {
    throw toAIServiceError(error);
  }
};
