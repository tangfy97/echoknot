export type AppLanguagePreference = "system" | "en" | "zh-CN" | "zh-TW";
export type AppThemeMode = "system" | "light" | "dark";
export type AppFontScale = "standard" | "large" | "largest";
export type AppProficiencyLevel = "beginnerA2" | "intermediateB1B2" | "advancedC1";

export type WordPartOfSpeech =
  | "noun"
  | "verb"
  | "adjective"
  | "adverb"
  | "pronoun"
  | "preposition"
  | "conjunction"
  | "determiner"
  | "interjection"
  | "numeral"
  | "particle"
  | "phrase"
  | "other";

export interface WordInfoField {
  label: string;
  value: string;
}

export interface WordGrammarInfo {
  partOfSpeech?: WordPartOfSpeech;
  article: string;
  headlineInfo: string;
  briefHint: string;
  pluralForm: string;
  diminutiveForm: string;
  presentForm: string;
  pastForm: string;
  pastParticiple: string;
  comparativeForm: string;
  superlativeForm: string;
  paradigm: WordInfoField[];
  notes: WordInfoField[];
}

export interface WordAIExpansion {
  exampleSentence: string;
  etymology?: string;
  synonyms: string[];
  grammar?: WordGrammarInfo;
  exampleClauses?: string[];
}

export interface WordEntry {
  id: string;
  word: string;
  translation: string;
  sampleUsage?: string;
  sampleUsageTranslation?: string;
  context?: string;
  language: string;
  createdAt: number;
  tags: string[];
  grammar?: WordGrammarInfo;
  aiExpansion?: WordAIExpansion;
}

export interface EchoStory {
  id: string;
  language: string;
  sourceStory: string;
  englishStory: string;
  selectedWordIDs: string[];
  selectedWords: string[];
  createdAt: number;
}

export interface AppSettings {
  targetLanguage: string;
  aiQuotaExceeded: boolean;
  showRecentPreview: boolean;
  onboardingSeen: boolean;
  showStoryCard: boolean;
  reliabilityNotesSeen: boolean;
  hasAcceptedLegalTerms: boolean;
  appLanguage: AppLanguagePreference;
  fontScale: AppFontScale;
  proficiencyLevel: AppProficiencyLevel;
  themeMode: AppThemeMode;
  recentKnotsVisibleCount: number;
  allKnotsCollapsedCount: number;
  echoSentenceLimit: number;
  dailyAutoFillCount: number;
  dailyEchoCount: number;
  dailyAICallDate: string;
  streakCount: number;
  lastKnotDateString: string;
  lastMutationAtMs: number;
  lastCloudSyncAtMs: number;
}

export interface PersistedState {
  vocab: WordEntry[];
  settings: AppSettings;
  recentEchos: EchoStory[];
  favoriteEchos: EchoStory[];
}
