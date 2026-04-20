import { startTransition, useEffect, useMemo, useState } from 'react';
import { autoFillWord, expandWord, isQuotaExceededError } from '../services/aiService';
import { DAILY_AUTO_FILL_LIMIT, DAILY_ECHO_LIMIT, MAX_FAVORITE_ECHOS, MAX_RECENT_ECHOS, getDefaultState, loadAppState, saveAppState } from '../services/knotStorage';
import { Locale, resolveLocale, t } from '../i18n';
import { exportStateAsJson, exportStateAsPdf } from '../lib/exporters';
import { makeEchoStory } from '../lib/uiHelpers';
import { EchoStory, PersistedState, WordEntry, WordGrammarInfo } from '../types';

type WordDraft = Omit<WordEntry, 'id' | 'createdAt' | 'aiExpansion'>;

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

const trimmed = (value?: string) => {
  const next = value?.trim();
  return next ? next : undefined;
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

const normalizeLeadingLowercase = (value: string) => {
  if (!value) return value;
  return value[0].toLowerCase() + value.slice(1);
};

const normalizedGrammar = (grammar?: WordGrammarInfo) => {
  if (!grammar) return undefined;
  const next: WordGrammarInfo = {
    ...grammar,
    article: grammar.article?.trim() || '',
    headlineInfo: grammar.headlineInfo?.trim() || '',
    briefHint: grammar.briefHint?.trim() || '',
    pluralForm: grammar.pluralForm?.trim() || '',
    diminutiveForm: grammar.diminutiveForm?.trim() || '',
    presentForm: grammar.presentForm?.trim() || '',
    pastForm: grammar.pastForm?.trim() || '',
    pastParticiple: grammar.pastParticiple?.trim() || '',
    comparativeForm: grammar.comparativeForm?.trim() || '',
    superlativeForm: grammar.superlativeForm?.trim() || '',
    paradigm: grammar.paradigm ?? [],
    notes: grammar.notes ?? [],
  };

  const hasContent = Boolean(
    next.partOfSpeech ||
      next.article ||
      next.headlineInfo ||
      next.briefHint ||
      next.pluralForm ||
      next.diminutiveForm ||
      next.presentForm ||
      next.pastForm ||
      next.pastParticiple ||
      next.comparativeForm ||
      next.superlativeForm ||
      next.paradigm.length ||
      next.notes.length
  );

  return hasContent ? next : undefined;
};

const normalizeWordEntry = (draft: WordDraft, original?: WordEntry): WordEntry => ({
  id: original?.id ?? crypto.randomUUID(),
  createdAt: original?.createdAt ?? nowMs(),
  word: draft.word.trim(),
  translation: draft.translation.trim() || '...',
  sampleUsage: trimmed(draft.sampleUsage),
  sampleUsageTranslation: trimmed(draft.sampleUsageTranslation),
  context: trimmed(draft.context),
  language: original?.language ?? draft.language,
  tags: draft.tags.map((tag) => tag.trim()).filter(Boolean),
  grammar: normalizedGrammar(draft.grammar),
  aiExpansion: original?.aiExpansion,
});

const resolveRuntimeLocale = (appLanguage: PersistedState['settings']['appLanguage']): Locale => resolveLocale(appLanguage);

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

  const addWord = async (draft: WordDraft) => {
    const createdEntry = normalizeWordEntry(draft);

    updateState((prev) =>
      withMutationTimestamp(
        updateStreakAfterCapture({
          ...prev,
          vocab: [createdEntry, ...prev.vocab],
        })
      )
    );

    try {
      const expansion = await expandWord(createdEntry.word, createdEntry.language, state.settings.proficiencyLevel);
      startTransition(() => {
        setState((prev) => ({
          ...prev,
          vocab: prev.vocab.map((entry) =>
            entry.id === createdEntry.id
              ? {
                  ...entry,
                  aiExpansion: expansion,
                  grammar: entry.grammar ?? expansion.grammar,
                }
              : entry
          ),
        }));
      });
    } catch (err) {
      if (isQuotaExceededError(err)) markAIQuotaExceeded();
      console.error('Linguistic expansion failed', err);
    }
  };

  const editWord = (id: string, draft: WordDraft) => {
    updateState((prev) =>
      withMutationTimestamp({
        ...prev,
        vocab: prev.vocab.map((entry) => (entry.id === id ? normalizeWordEntry(draft, entry) : entry)),
      })
    );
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

  const normalizeWordBookCapitalization = () => {
    updateState((prev) => {
      let didChange = false;
      const vocab = prev.vocab.map((entry) => {
        let word = normalizeLeadingLowercase(entry.word);
        let grammar = normalizedGrammar(entry.grammar);

        if (word !== entry.word) didChange = true;

        if (entry.language === 'Dutch') {
          const lowercased = word.toLowerCase();
          const articlePrefix = lowercased.startsWith('de ') ? 'de' : lowercased.startsWith('het ') ? 'het' : '';
          if (articlePrefix) {
            word = word.slice(articlePrefix.length + 1).trim();
            grammar = normalizedGrammar({
              ...(grammar ?? {
                article: '',
                headlineInfo: '',
                briefHint: '',
                pluralForm: '',
                diminutiveForm: '',
                presentForm: '',
                pastForm: '',
                pastParticiple: '',
                comparativeForm: '',
                superlativeForm: '',
                paradigm: [],
                notes: [],
              }),
              article: grammar?.article?.trim() || articlePrefix,
              partOfSpeech: grammar?.partOfSpeech ?? 'noun',
            });
            didChange = true;
          }
        }

        return word !== entry.word || grammar !== entry.grammar ? { ...entry, word, grammar } : entry;
      });

      return didChange ? withMutationTimestamp({ ...prev, vocab }) : prev;
    });
  };

  const refreshWordDetails = async (id: string) => {
    const existing = state.vocab.find((entry) => entry.id === id);
    if (!existing) {
      throw new Error(t(locale, 'detail_refresh_failed_missing'));
    }
    if (state.settings.aiQuotaExceeded) {
      throw new Error(t(locale, 'detail_refresh_failed_quota'));
    }
    if (state.settings.dailyAutoFillCount >= DAILY_AUTO_FILL_LIMIT) {
      throw new Error(t(locale, 'detail_refresh_failed_daily_limit', { limit: DAILY_AUTO_FILL_LIMIT }));
    }

    try {
      const refreshed = await autoFillWord(existing.word, existing.language, state.settings.proficiencyLevel);
      const updated: WordEntry = {
        ...existing,
        translation: trimmed(refreshed.translation) ?? existing.translation,
        sampleUsage: trimmed(refreshed.sampleUsage) ?? existing.sampleUsage,
        sampleUsageTranslation: trimmed(refreshed.sampleUsageTranslation) ?? existing.sampleUsageTranslation,
        grammar: normalizedGrammar(refreshed.grammar) ?? existing.grammar,
        aiExpansion: {
          exampleSentence: trimmed(refreshed.sampleUsage) ?? existing.aiExpansion?.exampleSentence ?? '',
          etymology: trimmed(refreshed.etymology) ?? existing.aiExpansion?.etymology,
          synonyms: refreshed.synonyms.length ? refreshed.synonyms : existing.aiExpansion?.synonyms ?? [],
          grammar: normalizedGrammar(refreshed.grammar) ?? existing.aiExpansion?.grammar ?? existing.grammar,
          exampleClauses: existing.aiExpansion?.exampleClauses ?? [],
        },
      };

      updateState((prev) => {
        const next = resetDailyAIQuotaIfNeeded(prev);
        return withMutationTimestamp({
          ...next,
          vocab: next.vocab.map((entry) => (entry.id === id ? updated : entry)),
          settings: {
            ...next.settings,
            dailyAutoFillCount: Math.min(next.settings.dailyAutoFillCount + 1, DAILY_AUTO_FILL_LIMIT),
          },
        });
      });

      return updated;
    } catch (err) {
      if (isQuotaExceededError(err)) {
        markAIQuotaExceeded();
        throw new Error(t(locale, 'detail_refresh_failed_quota'));
      }
      throw err instanceof Error ? err : new Error(String(err));
    }
  };

  const refreshWordBook = async () => {
    const ids = [...state.vocab.map((entry) => entry.id)];
    let refreshedCount = 0;

    for (const id of ids) {
      if (state.settings.dailyAutoFillCount + refreshedCount >= DAILY_AUTO_FILL_LIMIT) break;
      try {
        await refreshWordDetails(id);
        refreshedCount += 1;
      } catch (err) {
        if (refreshedCount === 0) throw err;
        break;
      }
    }

    return refreshedCount;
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

  const exportPdf = () => exportStateAsPdf(state, locale);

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
    editWord,
    deleteWord,
    normalizeWordBookCapitalization,
    refreshWordDetails,
    refreshWordBook,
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
