import React, { useDeferredValue, useMemo, useState } from 'react';
import { BookmarkIcon, HeartIcon, SparklesIcon, TrashIcon } from '@heroicons/react/24/outline';
import { Locale, t } from '../i18n';
import { generateEchoStory, isQuotaExceededError } from '../services/aiService';
import { EchoStory, WordEntry, AppProficiencyLevel } from '../types';
import { formatDate, getAnchor, learningLanguageLabel, matchesFirstLetterQuery, normalizedFirstLetterQuery, renderStoryContent } from '../lib/uiHelpers';

export const EchoView: React.FC<{
  vocab: WordEntry[];
  aiQuotaExceeded: boolean;
  remainingDailyEchos: number;
  targetLanguage: string;
  proficiencyLevel: AppProficiencyLevel;
  echoSentenceLimit: number;
  recentEchos: EchoStory[];
  favoriteEchos: EchoStory[];
  onQuotaExceeded: () => void;
  onConsumeEchoCredit: () => void;
  onSaveGeneratedEcho: (story: string, language: string, words: WordEntry[]) => EchoStory;
  onToggleFavoriteEcho: (id: string) => boolean;
  onDeleteEcho: (id: string) => void;
  onDeleteAllEchos: () => void;
  locale: Locale;
  isDarkMode: boolean;
}> = ({
  vocab,
  aiQuotaExceeded,
  remainingDailyEchos,
  targetLanguage,
  proficiencyLevel,
  echoSentenceLimit,
  recentEchos,
  favoriteEchos,
  onQuotaExceeded,
  onConsumeEchoCredit,
  onSaveGeneratedEcho,
  onToggleFavoriteEcho,
  onDeleteEcho,
  onDeleteAllEchos,
  locale,
  isDarkMode,
}) => {
  const [activeEcho, setActiveEcho] = useState<EchoStory | null>(recentEchos[0] ?? favoriteEchos[0] ?? null);
  const [loading, setLoading] = useState(false);
  const [selected, setSelected] = useState<Set<string>>(new Set());
  const [searchText, setSearchText] = useState('');
  const [languageFilter, setLanguageFilter] = useState<string>('all');
  const [savedEchoFilter, setSavedEchoFilter] = useState<string>('all');
  const [showTranslation, setShowTranslation] = useState(false);
  const deferredSearchText = useDeferredValue(searchText);

  const shellClass = isDarkMode
    ? 'rounded-[1.8rem] border border-white/10 bg-white/5 p-5 shadow-[0_24px_60px_-36px_rgba(0,0,0,0.45)] sm:p-6'
    : 'rounded-[1.8rem] border border-white/80 bg-white/74 p-5 shadow-[0_24px_60px_-34px_rgba(15,23,42,0.16)] sm:p-6';
  const rowClass = isDarkMode
    ? 'rounded-[1.2rem] border border-white/10 bg-white/5'
    : 'rounded-[1.2rem] border border-stone-200/80 bg-white/82';

  const ordered = useMemo(() => [...vocab].sort((a, b) => b.createdAt - a.createdAt), [vocab]);
  const filtered = useMemo(() => {
    const normalizedQuery = normalizedFirstLetterQuery(deferredSearchText);
    return ordered.filter((entry) => {
      if (languageFilter !== 'all' && entry.language !== languageFilter) return false;
      return matchesFirstLetterQuery(normalizedQuery, [entry.word, entry.translation, entry.context, entry.sampleUsage]);
    });
  }, [deferredSearchText, languageFilter, ordered]);

  const selectedWords = useMemo(() => ordered.filter((entry) => selected.has(entry.id)), [ordered, selected]);
  const selectedTerms = useMemo(() => selectedWords.map((word) => word.word), [selectedWords]);
  const languageOptions = Array.from(new Set(ordered.map((entry) => entry.language)));
  const savedEchoes = useMemo(() => {
    const seen = new Set<string>();
    return [...favoriteEchos, ...recentEchos].filter((echo) => {
      if (seen.has(echo.id)) return false;
      seen.add(echo.id);
      return savedEchoFilter === 'all' || echo.language === savedEchoFilter;
    });
  }, [favoriteEchos, recentEchos, savedEchoFilter]);
  const topAnchors = useMemo(() => {
    const counts = new Map<string, number>();
    ordered.forEach((entry) => {
      const anchor = getAnchor(entry);
      if (anchor === 'No anchor') return;
      counts.set(anchor, (counts.get(anchor) ?? 0) + 1);
    });
    return Array.from(counts.entries())
      .sort((lhs, rhs) => rhs[1] - lhs[1])
      .slice(0, 3)
      .map(([anchor]) => anchor);
  }, [ordered]);

  const isDailyQuotaExceeded = aiQuotaExceeded || remainingDailyEchos <= 0;

  const generate = async () => {
    if (isDailyQuotaExceeded || selectedWords.length < 3) return;
    setLoading(true);
    const promptWords = selectedWords.slice(0, 8);

    try {
      const result = await generateEchoStory(promptWords, targetLanguage, proficiencyLevel, echoSentenceLimit);
      const savedEcho = onSaveGeneratedEcho(result, targetLanguage, promptWords);
      onConsumeEchoCredit();
      setActiveEcho(savedEcho);
      setShowTranslation(false);
    } catch (error) {
      if (isQuotaExceededError(error)) onQuotaExceeded();
      window.alert(error instanceof Error ? error.message : t(locale, 'echo_story_failed'));
    } finally {
      setLoading(false);
    }
  };

  const toggleSelection = (id: string) => {
    setSelected((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  };

  const quickSelectRecent = () => setSelected(new Set(ordered.slice(0, 5).map((entry) => entry.id)));
  const quickSelectRandom = () => {
    const pool = [...ordered];
    const picked: string[] = [];
    while (pool.length > 0 && picked.length < 5) {
      const index = Math.floor(Math.random() * pool.length);
      picked.push(pool[index].id);
      pool.splice(index, 1);
    }
    setSelected(new Set(picked));
  };
  const quickSelectAnchor = (anchor: string) =>
    setSelected(new Set(ordered.filter((entry) => getAnchor(entry) === anchor).slice(0, 8).map((entry) => entry.id)));

  const favoriteIds = new Set(favoriteEchos.map((echo) => echo.id));

  return (
    <div className="mx-auto w-full max-w-6xl px-4 pb-32 pt-6 sm:px-6 lg:px-8">
      <header className="mb-6">
        <h1 className={`text-4xl font-semibold tracking-tight sm:text-5xl ${isDarkMode ? 'text-slate-50' : 'text-stone-900'}`}>{t(locale, 'echo_title')}</h1>
        <p className={`mt-2 max-w-2xl text-sm leading-7 sm:text-base ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>{t(locale, 'echo_subtitle')}</p>
      </header>

      <div className="grid gap-6 xl:grid-cols-[1.08fr_0.92fr]">
        <div className="space-y-6">
          <section className={shellClass}>
            <div className="mb-4 flex flex-wrap items-center justify-between gap-3">
              <h2 className={`text-xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-stone-900'}`}>{t(locale, 'echo_quick_select')}</h2>
              <p className={`text-sm ${isDailyQuotaExceeded ? 'text-red-400' : isDarkMode ? 'text-orange-300' : 'text-orange-700'}`}>
                {t(locale, 'ai_echo_remaining', { count: remainingDailyEchos })}
              </p>
            </div>
            <div className="flex flex-wrap gap-2">
              <button onClick={quickSelectRecent} className={`${rowClass} px-3 py-2 text-sm ${isDarkMode ? 'text-slate-200' : 'text-stone-700'}`}>{t(locale, 'echo_recent5')}</button>
              <button onClick={quickSelectRandom} className={`${rowClass} px-3 py-2 text-sm ${isDarkMode ? 'text-slate-200' : 'text-stone-700'}`}>{t(locale, 'echo_random5')}</button>
              <button onClick={() => setSelected(new Set())} className={`${rowClass} px-3 py-2 text-sm ${isDarkMode ? 'text-slate-200' : 'text-stone-700'}`}>{t(locale, 'echo_clear')}</button>
              {topAnchors.map((anchor) => (
                <button key={anchor} onClick={() => quickSelectAnchor(anchor)} className="rounded-full border border-orange-300 bg-orange-500/10 px-3 py-2 text-sm text-orange-500">
                  {t(locale, 'echo_anchor_prefix', { anchor })}
                </button>
              ))}
            </div>
          </section>

          <section className={shellClass}>
            <div className="mb-4 flex flex-col gap-3 lg:flex-row lg:items-end lg:justify-between">
              <div>
                <h2 className={`text-xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-stone-900'}`}>{t(locale, 'echo_choose_knots')}</h2>
                <p className={`mt-1 text-sm ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>{t(locale, 'echo_selected_count', { count: selectedWords.length })}</p>
              </div>
              <div className="grid gap-2 sm:grid-cols-[1fr_14rem]">
                <input
                  value={searchText}
                  onChange={(event) => setSearchText(event.target.value)}
                  placeholder={t(locale, 'dashboard_search_placeholder')}
                  className={`rounded-[1.1rem] border px-4 py-3 ${isDarkMode ? 'border-white/10 bg-slate-950/55 text-slate-100 placeholder:text-slate-500' : 'border-stone-200 bg-white text-stone-900 placeholder:text-stone-400'}`}
                />
                <select
                  value={languageFilter}
                  onChange={(event) => setLanguageFilter(event.target.value)}
                  className={`rounded-[1.1rem] border px-4 py-3 ${isDarkMode ? 'border-white/10 bg-slate-950/55 text-slate-100' : 'border-stone-200 bg-white text-stone-900'}`}
                >
                  <option value="all">{t(locale, 'dashboard_filter_all_languages')}</option>
                  {languageOptions.map((language) => (
                    <option key={language} value={language}>
                      {learningLanguageLabel(language, locale)}
                    </option>
                  ))}
                </select>
              </div>
            </div>
            <div className="max-h-[32rem] space-y-2 overflow-y-auto pr-1">
              {filtered.map((entry) => {
                const isSelected = selected.has(entry.id);
                return (
                  <button
                    key={entry.id}
                    onClick={() => toggleSelection(entry.id)}
                    className={`w-full rounded-[1.2rem] border px-4 py-3 text-left transition-colors ${
                      isSelected
                        ? 'border-orange-300 bg-orange-500/10'
                        : isDarkMode
                          ? 'border-white/10 bg-white/5 hover:bg-white/10'
                          : 'border-stone-200/80 bg-white/82 hover:bg-white'
                    }`}
                  >
                    <p className={`font-semibold ${isDarkMode ? 'text-slate-100' : 'text-stone-900'}`}>
                      {entry.word}
                      <span className={`font-normal ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}> · {entry.translation}</span>
                    </p>
                    <p className={`mt-1 text-xs ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                      {formatDate(entry.createdAt, locale)} · {getAnchor(entry) === 'No anchor' ? t(locale, 'no_memory_anchor') : getAnchor(entry)}
                    </p>
                  </button>
                );
              })}
            </div>
          </section>
        </div>

        <div className="space-y-6">
          <section className={shellClass}>
            <button
              onClick={generate}
              disabled={isDailyQuotaExceeded || loading || selectedWords.length < 3}
              className="w-full rounded-[1.3rem] border border-orange-300 bg-gradient-to-r from-orange-500 to-amber-500 px-5 py-4 text-base font-semibold text-white disabled:cursor-not-allowed disabled:border-stone-400 disabled:bg-stone-400"
            >
              {loading ? t(locale, 'echo_weaving') : t(locale, 'echo_generate')}
            </button>
            <p className={`mt-3 text-xs leading-6 ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>{t(locale, 'echo_min_rule')}</p>

            {activeEcho ? (
              <div className="mt-5">
                <div className="mb-4 flex flex-wrap items-center justify-between gap-3">
                  <div className="flex gap-2">
                    <button
                      onClick={() => setShowTranslation(false)}
                      className={`rounded-full px-3 py-1.5 text-sm ${!showTranslation ? 'bg-orange-500/10 text-orange-500' : isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}
                    >
                      {t(locale, 'echo_story_heading')}
                    </button>
                    <button
                      onClick={() => setShowTranslation(true)}
                      className={`rounded-full px-3 py-1.5 text-sm ${showTranslation ? 'bg-orange-500/10 text-orange-500' : isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}
                    >
                      {t(locale, 'echo_english_heading')}
                    </button>
                  </div>
                  <div className="flex gap-2">
                    <button
                      onClick={() => onToggleFavoriteEcho(activeEcho.id)}
                      className={`rounded-[1rem] border p-2 ${favoriteIds.has(activeEcho.id) ? 'border-orange-300 bg-orange-500/10 text-orange-500' : isDarkMode ? 'border-white/10 text-slate-300' : 'border-stone-200 text-stone-700'}`}
                    >
                      <HeartIcon className="h-4 w-4" />
                    </button>
                    <button
                      onClick={() => {
                        onDeleteEcho(activeEcho.id);
                        setActiveEcho(null);
                      }}
                      className="rounded-[1rem] border border-red-300/40 p-2 text-red-400 hover:bg-red-500/10"
                    >
                      <TrashIcon className="h-4 w-4" />
                    </button>
                  </div>
                </div>
                <div className={`${rowClass} p-4`}>
                  {showTranslation && activeEcho.englishStory
                    ? renderStoryContent(activeEcho.englishStory, [], isDarkMode)
                    : renderStoryContent(activeEcho.sourceStory, selectedTerms, isDarkMode)}
                </div>
              </div>
            ) : (
              <div className={`${rowClass} mt-5 p-5`}>
                <p className={`${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>{t(locale, 'echo_empty_state')}</p>
              </div>
            )}
          </section>

          <section className={shellClass}>
            <div className="mb-4 flex flex-wrap items-center justify-between gap-3">
              <h2 className={`text-xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-stone-900'}`}>{t(locale, 'echo_saved_title')}</h2>
              <div className="flex items-center gap-2">
                <select
                  value={savedEchoFilter}
                  onChange={(event) => setSavedEchoFilter(event.target.value)}
                  className={`rounded-[1rem] border px-3 py-2 text-sm ${isDarkMode ? 'border-white/10 bg-slate-950/55 text-slate-100' : 'border-stone-200 bg-white text-stone-900'}`}
                >
                  <option value="all">{t(locale, 'dashboard_filter_all_languages')}</option>
                  {languageOptions.map((language) => (
                    <option key={language} value={language}>
                      {learningLanguageLabel(language, locale)}
                    </option>
                  ))}
                </select>
                <button onClick={onDeleteAllEchos} className="rounded-[1rem] border border-red-300/40 px-3 py-2 text-sm font-medium text-red-400">
                  {t(locale, 'echo_delete_all')}
                </button>
              </div>
            </div>
            <div className="space-y-2">
              {savedEchoes.length === 0 ? (
                <div className={`${rowClass} p-4 text-sm ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>{t(locale, 'echo_saved_empty')}</div>
              ) : (
                savedEchoes.map((echo) => (
                  <button key={echo.id} onClick={() => setActiveEcho(echo)} className={`${rowClass} flex w-full items-start gap-3 p-4 text-left`}>
                    <div className={`mt-0.5 rounded-full p-2 ${favoriteIds.has(echo.id) ? 'bg-orange-500/10 text-orange-500' : isDarkMode ? 'bg-white/5 text-slate-300' : 'bg-stone-100 text-stone-700'}`}>
                      {favoriteIds.has(echo.id) ? <HeartIcon className="h-4 w-4" /> : <BookmarkIcon className="h-4 w-4" />}
                    </div>
                    <div className="min-w-0 flex-1">
                      <div className="flex items-center justify-between gap-3">
                        <p className={`font-medium ${isDarkMode ? 'text-slate-100' : 'text-stone-900'}`}>{learningLanguageLabel(echo.language, locale)}</p>
                        <span className={`text-xs ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>{formatDate(echo.createdAt, locale)}</span>
                      </div>
                      <p className={`mt-2 line-clamp-3 text-sm leading-7 ${isDarkMode ? 'text-slate-300' : 'text-stone-700'}`}>{echo.sourceStory}</p>
                    </div>
                  </button>
                ))
              )}
            </div>
          </section>
        </div>
      </div>
    </div>
  );
};
