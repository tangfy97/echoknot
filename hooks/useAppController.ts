import { useEffect, useMemo, useState } from 'react';
import { WordEntry } from '../types';
import { expandWord, isQuotaExceededError } from '../services/geminiService';
import { AppSettings, loadAppState, saveAppState } from '../services/knotStorage';
import { Locale, resolveLocale, t } from '../i18n';

const DEFAULT_SETTINGS: AppSettings = {
  targetLanguage: 'Dutch',
  aiQuotaExceeded: false,
  showRecentPreview: true,
  onboardingSeen: false,
  showStoryCard: true,
  appLanguage: 'system',
};

const resolveRuntimeLocale = (appLanguage: AppSettings['appLanguage']): Locale => {
  if (appLanguage === 'nb-NO') return 'en';
  return resolveLocale(appLanguage as 'system' | 'en' | 'zh-CN' | 'zh-TW');
};

export const useAppController = () => {
  const [vocab, setVocab] = useState<WordEntry[]>([]);
  const [settings, setSettings] = useState<AppSettings>(DEFAULT_SETTINGS);
  const [initialized, setInitialized] = useState(false);
  const [showWalkthrough, setShowWalkthrough] = useState(false);

  const locale = useMemo(() => resolveRuntimeLocale(settings.appLanguage), [settings.appLanguage]);

  useEffect(() => {
    const init = async () => {
      const state = await loadAppState();
      setVocab(state.vocab);
      setSettings(state.settings);
      setInitialized(true);
      if (!state.settings.onboardingSeen) setShowWalkthrough(true);
    };
    init();
  }, []);

  useEffect(() => {
    if (!initialized) return;
    saveAppState({ vocab, settings });
  }, [initialized, settings, vocab]);

  const markAIQuotaExceeded = () => {
    setSettings((prev) => ({ ...prev, aiQuotaExceeded: true }));
  };

  const closeWalkthrough = (goToAdd: boolean) => {
    setShowWalkthrough(false);
    setSettings((prev) => ({ ...prev, onboardingSeen: true }));
    window.location.hash = goToAdd ? '#/add' : '#/';
  };

  const replayWalkthrough = () => setShowWalkthrough(true);

  const addWord = async (entry: Omit<WordEntry, 'id' | 'createdAt'>) => {
    const newEntry: WordEntry = {
      ...entry,
      id: crypto.randomUUID(),
      createdAt: Date.now(),
    };
    setVocab((prev) => [newEntry, ...prev]);

    try {
      const expansion = await expandWord(newEntry.word, newEntry.language);
      setVocab((prev) => prev.map((v) => (v.id === newEntry.id ? { ...v, aiExpansion: expansion } : v)));
    } catch (err) {
      if (isQuotaExceededError(err)) markAIQuotaExceeded();
      console.error('Linguistic expansion failed', err);
    }
  };

  const deleteWord = (id: string) => {
    if (!window.confirm(t(locale, 'confirm_delete'))) return;
    setVocab((prev) => prev.filter((v) => v.id !== id));
  };

  return {
    vocab,
    settings,
    locale,
    showWalkthrough,
    setSettings,
    addWord,
    deleteWord,
    markAIQuotaExceeded,
    closeWalkthrough,
    replayWalkthrough,
  };
};

