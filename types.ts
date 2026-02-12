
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
  aiExpansion?: {
    exampleSentence: string;
    etymology?: string;
    synonyms: string[];
  };
}

export interface AppState {
  vocab: WordEntry[];
  targetLanguage: string;
}

export enum View {
  DASHBOARD = 'DASHBOARD',
  ADD = 'ADD',
  ECHO = 'ECHO',
  SETTINGS = 'SETTINGS'
}
