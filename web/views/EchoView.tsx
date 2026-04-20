import React, { useDeferredValue, useMemo, useState } from 'react';
import { BookmarkIcon, HeartIcon, SparklesIcon, TrashIcon } from '@heroicons/react/24/outline';
import { Locale, t } from '../i18n';
import { generateEchoStory, isQuotaExceededError } from '../services/aiService';
import { formatDate, getAnchor, renderStoryContent } from '../lib/uiHelpers';
import { AppProficiencyLevel, EchoStory, WordEntry } from '../types';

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
  const [showTranslation, setShowTranslation] = useState(false);
  const deferredSearchText = useDeferredValue(searchText);

  const shellClass = isDarkMode
    ? 'rounded-[1.75rem] border border-white/10 bg-white/5 p-6'
    : 'rounded-[1.75rem] border border-white/80 bg-white/75 p-6 shadow-[0_24px_60px_-34px_rgba(15,23,42,0.3)]';

  const ordered = useMemo(() => [...vocab].sort((a, b) => b.createdAt - a.createdAt), [vocab]);
  const filtered = useMemo(() => {
    const query = deferredSearchText.trim().toLowerCase();
    return ordered.filter((entry) => {
      if (languageFilter !== 'all' && entry.language !== languageFilter) return false;
      if (!query) return true;
      return [entry.word, entry.translation, entry.context, entry.sampleUsage]
        .filter(Boolean)
        .some((value) => value!.toLowerCase().includes(query));
    });
  }, [deferredSearchText, languageFilter, ordered]);

  const selectedWords = useMemo(() => ordered.filter((entry) => selected.has(entry.id)), [ordered, selected]);
  const selectedTerms = useMemo(() => selectedWords.map((word) => word.word), [selectedWords]);
  const topAnchors = useMemo(() => {
    const counts = new Map<string, number>();
    ordered.forEach((entry) => {
      const anchor = getAnchor(entry);
      if (anchor === 'No anchor') return;
      counts.set(anchor, (counts.get(anchor) || 0) + 1);
    });
    return Array.from(counts.entries())
      .sort((a, b) => b[1] - a[1])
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
      alert(error instanceof Error ? error.message : 'Could not generate echo');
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
  const languageOptions = Array.from(new Set(ordered.map((entry) => entry.language)));

  return (
    <div className="mx-auto max-w-5xl px-6 pb-28 pt-10 md:px-8">
      <header className="mb-8">
        <h1 className={`text-4xl font-bold tracking-tight md:text-5xl ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{t(locale, 'echo_title')}</h1>
        <p className={`mt-2 max-w-2xl text-sm leading-7 md:text-base ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{t(locale, 'echo_subtitle')}</p>
      </header>

      <div className="grid gap-6 lg:grid-cols-[1.2fr_0.95fr]">
        <div className="space-y-6">
          <section className={shellClass}>
            <div className="mb-4 flex flex-wrap items-center justify-between gap-3">
              <h2 className={`text-xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{t(locale, 'echo_quick_select')}</h2>
              <p className={`text-sm ${isDailyQuotaExceeded ? 'text-red-400' : isDarkMode ? 'text-orange-300' : 'text-orange-700'}`}>
                {t(locale, 'ai_echo_remaining', { count: remainingDailyEchos })}
              </p>
            </div>
            <div className="flex flex-wrap gap-2">
              <button onClick={quickSelectRecent} className={`rounded-full border px-3 py-2 text-sm ${isDarkMode ? 'border-white/10 text-slate-300 hover:bg-white/5' : 'border-slate-200 text-slate-700 hover:bg-slate-50'}`}>{t(locale, 'echo_recent5')}</button>
              <button onClick={quickSelectRandom} className={`rounded-full border px-3 py-2 text-sm ${isDarkMode ? 'border-white/10 text-slate-300 hover:bg-white/5' : 'border-slate-200 text-slate-700 hover:bg-slate-50'}`}>{t(locale, 'echo_random5')}</button>
              <button onClick={() => setSelected(new Set())} className={`rounded-full border px-3 py-2 text-sm ${isDarkMode ? 'border-white/10 text-slate-300 hover:bg-white/5' : 'border-slate-200 text-slate-700 hover:bg-slate-50'}`}>{t(locale, 'echo_clear')}</button>
              {topAnchors.map((anchor) => (
                <button key={anchor} onClick={() => quickSelectAnchor(anchor)} className="rounded-full border border-orange-300 bg-orange-500/10 px-3 py-2 text-sm text-orange-500">
                  {t(locale, 'echo_anchor_prefix', { anchor })}
                </button>
              ))}
            </div>
          </section>

          <section className={shellClass}>
            <div className="mb-4 flex flex-col gap-3 md:flex-row md:items-end md:justify-between">
              <div>
                <h2 className={`text-xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{t(locale, 'echo_choose_knots')}</h2>
                <p className={`mt-1 text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{t(locale, 'echo_selected_count', { count: selectedWords.length })}</p>
              </div>
              <div className="grid gap-2 md:grid-cols-[1fr_auto]">
                <input
                  value={searchText}
                  onChange={(event) => setSearchText(event.target.value)}
                  placeholder="Search knots"
                  className={`rounded-2xl border px-4 py-2.5 ${isDarkMode ? 'border-white/10 bg-slate-950/60 text-slate-100 placeholder:text-slate-500' : 'border-slate-200 bg-white/90 text-slate-900 placeholder:text-slate-400'}`}
                />
                <select
                  value={languageFilter}
                  onChange={(event) => setLanguageFilter(event.target.value)}
                  className={`rounded-2xl border px-4 py-2.5 ${isDarkMode ? 'border-white/10 bg-slate-950/60 text-slate-100' : 'border-slate-200 bg-white/90 text-slate-900'}`}
                >
                  <option value="all">All languages</option>
                  {languageOptions.map((language) => (
                    <option key={language} value={language}>
                      {language}
                    </option>
                  ))}
                </select>
              </div>
            </div>
            <div className="max-h-[420px] space-y-2 overflow-y-auto pr-1">
              {filtered.map((entry) => {
                const isSelected = selected.has(entry.id);
                return (
                  <button
                    key={entry.id}
                    onClick={() => toggleSelection(entry.id)}
                    className={`w-full rounded-[1.35rem] border px-4 py-3 text-left transition-colors ${
                      isSelected
                        ? 'border-orange-300 bg-orange-500/10'
                        : isDarkMode
                          ? 'border-white/10 bg-white/5 hover:bg-white/10'
                          : 'border-white/80 bg-white/78 hover:bg-white'
                    }`}
                  >
                    <p className={`font-semibold ${isDarkMode ? 'text-slate-100' : 'text-slate-900'}`}>
                      {entry.word}
                      <span className={`font-normal ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}> · {entry.translation}</span>
                    </p>
                    <p className={`mt-1 text-xs ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>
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
              className="w-full rounded-[1.4rem] border border-orange-300 bg-gradient-to-r from-orange-500 to-amber-500 px-5 py-4 font-semibold text-white disabled:cursor-not-allowed disabled:border-slate-500 disabled:bg-slate-500"
            >
              {loading ? t(locale, 'echo_weaving') : t(locale, 'echo_generate')}
            </button>
            <p className={`mt-3 text-xs leading-6 ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{t(locale, 'echo_min_rule')}</p>

            {activeEcho ? (
              <div className="mt-5">
                <div className="mb-4 flex items-center justify-between gap-3">
                  <div className="flex gap-2">
                    <button
                      onClick={() => setShowTranslation(false)}
                      className={`rounded-full px-3 py-1.5 text-sm ${!showTranslation ? 'bg-orange-500/10 text-orange-500' : isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}
                    >
                      {t(locale, 'echo_story_heading')}
                    </button>
                    <button
                      onClick={() => setShowTranslation(true)}
                      className={`rounded-full px-3 py-1.5 text-sm ${showTranslation ? 'bg-orange-500/10 text-orange-500' : isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}
                    >
                      {t(locale, 'echo_english_heading')}
                    </button>
                  </div>
                  <div className="flex gap-2">
                    <button
                      onClick={() => onToggleFavoriteEcho(activeEcho.id)}
                      className={`rounded-xl border p-2 ${favoriteIds.has(activeEcho.id) ? 'border-orange-300 bg-orange-500/10 text-orange-500' : isDarkMode ? 'border-white/10 text-slate-300' : 'border-slate-200 text-slate-700'}`}
                    >
                      <HeartIcon className="h-4 w-4" />
                    </button>
                    <button
                      onClick={() => {
                        onDeleteEcho(activeEcho.id);
                        setActiveEcho(null);
                      }}
                      className="rounded-xl border border-red-300/40 p-2 text-red-400 hover:bg-red-500/10"
                    >
                      <TrashIcon className="h-4 w-4" />
                    </button>
                  </div>
                </div>
                <div className={`rounded-[1.4rem] border p-4 ${isDarkMode ? 'border-white/10 bg-white/5' : 'border-white/80 bg-white/82'}`}>
                  {showTranslation && activeEcho.englishStory
                    ? renderStoryContent(activeEcho.englishStory)
                    : renderStoryContent(activeEcho.sourceStory, selectedTerms)}
                </div>
              </div>
            ) : (
              <div className={`mt-5 rounded-[1.4rem] border px-5 py-10 text-center ${isDarkMode ? 'border-white/10 bg-white/5 text-slate-400' : 'border-slate-200 bg-slate-50 text-slate-500'}`}>
                Select at least 3 knots and generate an echo.
              </div>
            )}
          </section>

          <section className={shellClass}>
            <div className="mb-4 flex items-center justify-between">
              <h2 className={`text-xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>Saved echos</h2>
              <button onClick={onDeleteAllEchos} className="text-sm text-red-400">Clear all</button>
            </div>

            <div className="space-y-4">
              {[
                { title: 'Favorites', icon: HeartIcon, data: favoriteEchos },
                { title: 'Recent', icon: BookmarkIcon, data: recentEchos },
              ].map((section) => (
                <div key={section.title}>
                  <div className="mb-2 flex items-center gap-2">
                    <section.icon className={`h-4 w-4 ${section.title === 'Favorites' ? 'text-orange-500' : isDarkMode ? 'text-slate-400' : 'text-slate-500'}`} />
                    <h3 className={`text-sm font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{section.title}</h3>
                  </div>
                  <div className="space-y-2">
                    {section.data.length === 0 ? (
                      <div className={`rounded-2xl border px-4 py-3 text-sm ${isDarkMode ? 'border-white/10 bg-white/5 text-slate-500' : 'border-slate-200 bg-slate-50 text-slate-500'}`}>
                        No {section.title.toLowerCase()} echos yet.
                      </div>
                    ) : (
                      section.data.map((echo) => (
                        <button
                          key={echo.id}
                          onClick={() => {
                            setActiveEcho(echo);
                            setShowTranslation(false);
                          }}
                          className={`w-full rounded-[1.25rem] border px-4 py-3 text-left ${activeEcho?.id === echo.id ? 'border-orange-300 bg-orange-500/10' : isDarkMode ? 'border-white/10 bg-white/5 hover:bg-white/10' : 'border-white/80 bg-white/78 hover:bg-white'}`}
                        >
                          <div className="flex items-start justify-between gap-3">
                            <div>
                              <p className={`font-semibold ${isDarkMode ? 'text-slate-100' : 'text-slate-900'}`}>{echo.selectedWords.slice(0, 3).join(', ') || 'Saved echo'}</p>
                              <p className={`mt-1 line-clamp-2 text-sm leading-6 ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{echo.sourceStory}</p>
                            </div>
                            <span className={`text-xs ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{formatDate(echo.createdAt, locale)}</span>
                          </div>
                        </button>
                      ))
                    )}
                  </div>
                </div>
              ))}
            </div>
          </section>
        </div>
      </div>
    </div>
  );
};
