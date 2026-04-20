import { startTransition, useEffect, useMemo, useState } from 'react';
import { expandWord, isQuotaExceededError } from '../services/aiService';
import { DAILY_AUTO_FILL_LIMIT, DAILY_ECHO_LIMIT, MAX_FAVORITE_ECHOS, MAX_RECENT_ECHOS, getDefaultState, loadAppState, saveAppState } from '../services/knotStorage';
import { Locale, resolveLocale, t } from '../i18n';
import { exportStateAsJson, exportStateAsPdf } from '../lib/exporters';
import { makeEchoStory } from '../lib/uiHelpers';
import { EchoStory, PersistedState, WordEntry } from '../types';

const nowMs = () => Date.now();

const todayDateString = () =>
  new Intl.DateTimeFormat('en-CA', {
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(new Date());

const yesterdayDateString = () => {
  const date = new Date();
  date.setDate(date.getDate() - 1);
  return new Intl.DateTimeFormat('en-CA', {
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(date);
};

const dedupeEchos = (echos: EchoStory[]) => {
  const seen = new Set<string>();
  return echos.filter((echo) => {
    if (seen.has(echo.id)) return false;
    seen.add(echo.id);
    return true;
  });
};

const capRecentEchos = (echos: EchoStory[]) => dedupeEchos(echos).slice(0, MAX_RECENT_ECHOS);
const capFavoriteEchos = (echos: EchoStory[]) => dedupeEchos(echos).slice(0, MAX_FAVORITE_ECHOS);

const withMutationTimestamp = (state: PersistedState): PersistedState => ({
  ...state,
  settings: {
    ...state.settings,
    lastMutationAtMs: nowMs(),
  },
});

const resetDailyAIQuotaIfNeeded = (state: PersistedState): PersistedState => {
  const today = todayDateString();
  if (state.settings.dailyAICallDate === today) return state;

  return {
    ...state,
    settings: {
      ...state.settings,
      dailyAutoFillCount: 0,
      dailyEchoCount: 0,
      dailyAICallDate: today,
    },
  };
};

const updateStreakAfterCapture = (state: PersistedState): PersistedState => {
  const today = todayDateString();
  if (state.settings.lastKnotDateString === today) return state;

  const yesterday = yesterdayDateString();
  return {
    ...state,
    settings: {
      ...state.settings,
      streakCount: state.settings.lastKnotDateString === yesterday ? state.settings.streakCount + 1 : 1,
      lastKnotDateString: today,
    },
  };
};

const resolveRuntimeLocale = (appLanguage: PersistedState['settings']['appLanguage']): Locale => {
  return resolveLocale(appLanguage);
};

export const useAppController = () => {
  const [state, setState] = useState<PersistedState>(getDefaultState());
  const [initialized, setInitialized] = useState(false);
  const [showWalkthrough, setShowWalkthrough] = useState(false);

  const locale = useMemo(() => resolveRuntimeLocale(state.settings.appLanguage), [state.settings.appLanguage]);

  useEffect(() => {
    const init = async () => {
      const loaded = resetDailyAIQuotaIfNeeded(await loadAppState());
      startTransition(() => {
        setState(loaded);
        setInitialized(true);
        if (!loaded.settings.onboardingSeen) setShowWalkthrough(true);
      });
    };
    void init();
  }, []);

  useEffect(() => {
    if (!initialized) return;
    void saveAppState(state);
  }, [initialized, state]);

  const updateState = (mutate: (draft: PersistedState) => PersistedState) => {
    setState((prev) => mutate(prev));
  };

  const updateSettings = (mutate: (settings: PersistedState['settings']) => PersistedState['settings']) => {
    updateState((prev) => {
      const next = resetDailyAIQuotaIfNeeded(prev);
      return withMutationTimestamp({
        ...next,
        settings: mutate(next.settings),
      });
    });
  };

  const markAIQuotaExceeded = () => {
    updateSettings((settings) => ({ ...settings, aiQuotaExceeded: true }));
  };

  const consumeAutoFillCredit = () => {
    updateState((prev) => {
      const next = resetDailyAIQuotaIfNeeded(prev);
      if (next.settings.dailyAutoFillCount >= DAILY_AUTO_FILL_LIMIT) return next;
      return withMutationTimestamp({
        ...next,
        settings: {
          ...next.settings,
          dailyAutoFillCount: next.settings.dailyAutoFillCount + 1,
        },
      });
    });
  };

  const consumeEchoCredit = () => {
    updateState((prev) => {
      const next = resetDailyAIQuotaIfNeeded(prev);
      if (next.settings.dailyEchoCount >= DAILY_ECHO_LIMIT) return next;
      return withMutationTimestamp({
        ...next,
        settings: {
          ...next.settings,
          dailyEchoCount: next.settings.dailyEchoCount + 1,
        },
      });
    });
  };

  const closeWalkthrough = (goToAdd: boolean) => {
    setShowWalkthrough(false);
    updateSettings((settings) => ({ ...settings, onboardingSeen: true }));
    window.location.hash = goToAdd ? '#/add' : '#/';
  };

  const replayWalkthrough = () => setShowWalkthrough(true);

  const addWord = async (entry: Omit<WordEntry, 'id' | 'createdAt' | 'aiExpansion'>) => {
    const createdEntry: WordEntry = {
      ...entry,
      id: crypto.randomUUID(),
      createdAt: nowMs(),
    };

    updateState((prev) => withMutationTimestamp(updateStreakAfterCapture({
      ...prev,
      vocab: [createdEntry, ...prev.vocab],
    })));

    try {
      const expansion = await expandWord(createdEntry.word, createdEntry.language, state.settings.proficiencyLevel);
      startTransition(() => {
        setState((prev) => ({
          ...prev,
          vocab: prev.vocab.map((vocabEntry) =>
            vocabEntry.id === createdEntry.id
              ? {
                  ...vocabEntry,
                  aiExpansion: expansion,
                  grammar: vocabEntry.grammar ?? expansion.grammar,
                }
              : vocabEntry
          ),
        }));
      });
    } catch (err) {
      if (isQuotaExceededError(err)) markAIQuotaExceeded();
      console.error('Linguistic expansion failed', err);
    }
  };

  const deleteWord = (id: string) => {
    if (!window.confirm(t(locale, 'confirm_delete'))) return;
    updateState((prev) =>
      withMutationTimestamp({
        ...prev,
        vocab: prev.vocab.filter((entry) => entry.id !== id),
      })
    );
  };

  const saveGeneratedEcho = (story: string, language: string, words: WordEntry[]) => {
    const echo = makeEchoStory(story, language, words);
    updateState((prev) =>
      withMutationTimestamp({
        ...prev,
        recentEchos: capRecentEchos([echo, ...prev.recentEchos]),
      })
    );
    return echo;
  };

  const toggleFavoriteEcho = (id: string) => {
    let didFavorite = false;
    updateState((prev) => {
      const existingIndex = prev.favoriteEchos.findIndex((echo) => echo.id === id);
      if (existingIndex >= 0) {
        return withMutationTimestamp({
          ...prev,
          favoriteEchos: prev.favoriteEchos.filter((echo) => echo.id !== id),
        });
      }

      const candidate = prev.recentEchos.find((echo) => echo.id === id);
      if (!candidate || prev.favoriteEchos.length >= MAX_FAVORITE_ECHOS) return prev;
      didFavorite = true;
      return withMutationTimestamp({
        ...prev,
        favoriteEchos: capFavoriteEchos([candidate, ...prev.favoriteEchos]),
      });
    });
    return didFavorite;
  };

  const deleteEcho = (id: string) => {
    updateState((prev) =>
      withMutationTimestamp({
        ...prev,
        recentEchos: prev.recentEchos.filter((echo) => echo.id !== id),
        favoriteEchos: prev.favoriteEchos.filter((echo) => echo.id !== id),
      })
    );
  };

  const deleteAllEchos = () => {
    updateState((prev) =>
      withMutationTimestamp({
        ...prev,
        recentEchos: [],
        favoriteEchos: [],
      })
    );
  };

  const resetAllData = () => {
    if (!window.confirm(t(locale, 'settings_reset_confirm_body'))) return;
    const reset = getDefaultState();
    setState(reset);
    setShowWalkthrough(true);
    window.location.hash = '#/';
  };

  const exportJson = () => {
    exportStateAsJson(state);
  };

  const exportPdf = () => {
    return exportStateAsPdf(state, locale);
  };

  const remainingDailyAutoFills = Math.max(0, DAILY_AUTO_FILL_LIMIT - state.settings.dailyAutoFillCount);
  const remainingDailyEchos = Math.max(0, DAILY_ECHO_LIMIT - state.settings.dailyEchoCount);
  const hasStreakToday = state.settings.lastKnotDateString === todayDateString();

  return {
    state,
    vocab: state.vocab,
    settings: state.settings,
    recentEchos: state.recentEchos,
    favoriteEchos: state.favoriteEchos,
    locale,
    initialized,
    showWalkthrough,
    remainingDailyAutoFills,
    remainingDailyEchos,
    hasStreakToday,
    updateSettings,
    addWord,
    deleteWord,
    markAIQuotaExceeded,
    consumeAutoFillCredit,
    consumeEchoCredit,
    closeWalkthrough,
    replayWalkthrough,
    saveGeneratedEcho,
    toggleFavoriteEcho,
    deleteEcho,
    deleteAllEchos,
    resetAllData,
    exportJson,
    exportPdf,
  };
};
