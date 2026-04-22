export type ProficiencyLevel = "beginnerA2" | "intermediateB1B2" | "advancedC1";

export interface WordInfoField {
  label: string;
  value: string;
}

export interface WordGrammarInfo {
  partOfSpeech: string;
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
  briefExplanation: string;
  etymology: string;
  synonyms: string[];
  grammar?: WordGrammarInfo;
  exampleClauses: string[];
}

export interface WordEntry {
  id: string;
  word: string;
  translation: string;
  sampleUsage: string;
  sampleUsageTranslation: string;
  context: string;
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
  translationStory: string;
  selectedWordIDs: string[];
  selectedWords: string[];
  createdAt: number;
}

export interface AppSettings {
  targetLanguage: string;
  onboardingSeen: boolean;
  showRecentPreview: boolean;
  recentKnotsVisibleCount: number;
  allKnotsCollapsedCount: number;
  proficiencyLevel: ProficiencyLevel;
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

export interface LanguageGrammarField {
  key: string;
  label: string;
  placeholder: string;
  full?: boolean;
}

export interface LanguageGrammarProfile {
  languageLabel: string;
  summaryPlaceholder: string;
  briefHintPlaceholder: string;
  article: { label: string; placeholder: string } | null;
  fields: LanguageGrammarField[];
}

export interface AddWordResult {
  state: PersistedState;
  entry: WordEntry | null;
}

export interface SaveEchoResult {
  state: PersistedState;
  echo: EchoStory;
}

export interface ToggleFavoriteResult {
  state: PersistedState;
  added: boolean;
}

export const DAILY_AUTO_FILL_LIMIT: number;
export const DAILY_ECHO_LIMIT: number;
export const MAX_RECENT_ECHOS: number;
export const MAX_FAVORITE_ECHOS: number;
export const PRIMARY_STATE_KEY: string;
export const BACKUP_STATE_KEY: string;
export const LEARNING_LANGUAGE_OPTIONS: Array<{ value: string; label: string }>;
export const LANGUAGE_GRAMMAR_PROFILES: Record<string, LanguageGrammarProfile>;
export const DEFAULT_SETTINGS: AppSettings;
export const DEFAULT_STATE: PersistedState;

export function clone<T>(value: T): T;
export function generateId(prefix?: string): string;
export function normalizeTargetLanguage(value: string): string;
export function getLanguageGrammarProfile(language: string): LanguageGrammarProfile;
export function createEmptyGrammar(): WordGrammarInfo;
export function normalizeGrammar(value: unknown): WordGrammarInfo | undefined;
export function normalizeWordEntry(value: unknown): WordEntry | null;
export function normalizeEchoStory(value: unknown): EchoStory | null;
export function normalizeSettings(value: unknown): AppSettings;
export function normalizeState(value: unknown): PersistedState;
export function todayDateString(date?: Date): string;
export function yesterdayDateString(date?: Date): string;
export function withMutationTimestamp(state: PersistedState, timestamp?: number): PersistedState;
export function resetDailyAIQuotaIfNeeded(state: PersistedState, date?: Date): PersistedState;
export function updateStreakAfterCapture(state: PersistedState, date?: Date): PersistedState;
export function getRemainingDailyAutoFills(state: PersistedState): number;
export function getRemainingDailyEchos(state: PersistedState): number;
export function consumeAutoFillCredit(state: PersistedState, timestamp?: number): PersistedState;
export function consumeEchoCredit(state: PersistedState, timestamp?: number): PersistedState;
export function createWordEntry(draft: Partial<WordEntry>, timestamp?: number): WordEntry | null;
export function addWord(state: PersistedState, draft: Partial<WordEntry>, timestamp?: number): AddWordResult;
export function editWord(state: PersistedState, id: string, draft: Partial<WordEntry>, timestamp?: number): PersistedState;
export function deleteWord(state: PersistedState, id: string, timestamp?: number): PersistedState;
export function normalizeWordBookCapitalization(state: PersistedState, timestamp?: number): PersistedState;
export function splitEchoStory(story: string): { source: string; translation: string };
export function makeEchoStory(story: string, language: string, words: WordEntry[], timestamp?: number): EchoStory;
export function saveGeneratedEcho(
  state: PersistedState,
  story: string,
  language: string,
  words: WordEntry[],
  timestamp?: number
): SaveEchoResult;
export function toggleFavoriteEcho(state: PersistedState, echoId: string, timestamp?: number): ToggleFavoriteResult;
export function deleteEcho(state: PersistedState, echoId: string, timestamp?: number): PersistedState;
export function deleteAllEchos(state: PersistedState, timestamp?: number): PersistedState;
export function hasMeaningfulState(state: PersistedState): boolean;
export function getEffectiveMutationAtMs(state: PersistedState): number;
export function normalizeStateForCloudSync(state: PersistedState): PersistedState;
export function withCloudSyncTimestamp(state: PersistedState, timestamp: number): PersistedState;
export function shouldPreferLocalState(localState: PersistedState, remoteUpdatedAtMs: number): boolean;
export function resolveSyncAction(
  localState: PersistedState,
  remoteState?: PersistedState | null
): { decision: "push_local" | "pull_remote" | "keep_local"; state: PersistedState };
export function sortWordsByCreatedAtDesc(words: WordEntry[]): WordEntry[];
export function normalizeSearchText(value: string): string;
export function matchesSearchText(query: string, fields: Array<string | undefined>): boolean;
export function getAnchor(entry: Partial<WordEntry>): string;
