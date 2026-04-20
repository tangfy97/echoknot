import React, { useDeferredValue, useMemo, useState } from 'react';
import { ChevronRightIcon, FireIcon, MagnifyingGlassIcon } from '@heroicons/react/24/outline';
import { Link } from 'react-router-dom';
import { Locale, t } from '../i18n';
import { contextHints, displayWord, formatDate, formatTime, getAnchor, learningLanguageLabel, matchesFirstLetterQuery, normalizedFirstLetterQuery } from '../lib/uiHelpers';
import { AppSettings, WordEntry } from '../types';
import { KnotDetailModal } from '../components/words/KnotDetailModal';

type GroupBy = 'date' | 'anchor' | 'language';
type WordDraft = Omit<WordEntry, 'id' | 'createdAt' | 'aiExpansion'>;

export const DashboardView: React.FC<{
  vocab: WordEntry[];
  settings: AppSettings;
  hasStreakToday: boolean;
  onDelete: (id: string) => void;
  onEdit: (id: string, draft: WordDraft) => void;
  onRefreshDetails: (id: string) => Promise<WordEntry>;
  onReplayWalkthrough: () => void;
  locale: Locale;
  isDarkMode: boolean;
}> = ({ vocab, settings, hasStreakToday, onDelete, onEdit, onRefreshDetails, onReplayWalkthrough, locale, isDarkMode }) => {
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [groupBy, setGroupBy] = useState<GroupBy>('date');
  const [languageFilter, setLanguageFilter] = useState<string>('all');
  const [searchText, setSearchText] = useState('');
  const [expandedAllKnots, setExpandedAllKnots] = useState(false);
  const deferredSearchText = useDeferredValue(searchText);

  const shellClass = isDarkMode
    ? 'rounded-[1.8rem] border border-white/10 bg-white/5 shadow-[0_24px_60px_-36px_rgba(0,0,0,0.45)]'
    : 'rounded-[1.8rem] border border-white/80 bg-white/72 shadow-[0_24px_60px_-34px_rgba(15,23,42,0.16)]';
  const rowClass = isDarkMode
    ? 'rounded-[1.25rem] border border-white/10 bg-white/5'
    : 'rounded-[1.25rem] border border-stone-200/80 bg-white/82';

  const ordered = useMemo(() => [...vocab].sort((a, b) => b.createdAt - a.createdAt), [vocab]);
  const selected = ordered.find((entry) => entry.id === selectedId) ?? null;
  const knotOfTheDay = ordered[0] ?? null;

  const filtered = useMemo(() => {
    const normalizedQuery = normalizedFirstLetterQuery(deferredSearchText);
    return ordered.filter((entry) => {
      if (languageFilter !== 'all' && entry.language !== languageFilter) return false;
      return matchesFirstLetterQuery(normalizedQuery, [entry.word, displayWord(entry), entry.translation, entry.context, entry.sampleUsage]);
    });
  }, [deferredSearchText, languageFilter, ordered]);

  const grouped = useMemo(() => {
    const map = new Map<string, WordEntry[]>();
    filtered.forEach((entry) => {
      const key =
        groupBy === 'date'
          ? formatDate(entry.createdAt, locale)
          : groupBy === 'language'
            ? learningLanguageLabel(entry.language, locale)
            : getAnchor(entry) === 'No anchor'
              ? t(locale, 'no_memory_anchor')
              : getAnchor(entry);
      map.set(key, [...(map.get(key) ?? []), entry]);
    });
    return Array.from(map.entries());
  }, [filtered, groupBy, locale]);

  const visibleGrouped = useMemo(() => {
    if (expandedAllKnots) return grouped;
    let remaining = Math.max(5, settings.allKnotsCollapsedCount);
    const next: Array<[string, WordEntry[]]> = [];
    for (const [group, entries] of grouped) {
      if (remaining <= 0) break;
      const slice = entries.slice(0, remaining);
      if (slice.length > 0) next.push([group, slice]);
      remaining -= slice.length;
    }
    return next;
  }, [expandedAllKnots, grouped, settings.allKnotsCollapsedCount]);

  const recentEntries = ordered.slice(0, Math.max(1, settings.recentKnotsVisibleCount));
  const languages = Array.from(new Set(ordered.map((entry) => entry.language)));
  const collapsedCount = visibleGrouped.reduce((count, [, entries]) => count + entries.length, 0);

  return (
    <div className="mx-auto w-full max-w-6xl px-4 pb-32 pt-6 sm:px-6 lg:px-8">
      <header className="mb-6 flex flex-col gap-4 lg:flex-row lg:items-end lg:justify-between">
        <div>
          <div className={`inline-flex items-center gap-2 rounded-full px-3 py-1.5 text-sm ${isDarkMode ? 'bg-orange-400/12 text-orange-200' : 'bg-orange-100 text-orange-700'}`}>
            <FireIcon className="h-4 w-4" />
            {settings.streakCount > 0 ? t(locale, 'streak_label', { count: settings.streakCount }) : t(locale, 'streak_start')}
          </div>
          <h1 className={`mt-3 text-4xl font-semibold tracking-tight sm:text-5xl ${isDarkMode ? 'text-slate-50' : 'text-stone-900'}`}>
            {t(locale, 'header_home_title')}
          </h1>
          <p className={`mt-2 max-w-2xl text-sm leading-7 sm:text-base ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>
            {t(locale, 'header_home_subtitle', { count: vocab.length })}
            {settings.streakCount > 0 && (
              <span className={`ml-2 ${isDarkMode ? 'text-slate-500' : 'text-stone-400'}`}>
                {hasStreakToday ? t(locale, 'streak_today_done') : t(locale, 'streak_today_goal')}
              </span>
            )}
          </p>
        </div>
        <div className="flex flex-wrap gap-2">
          <button
            onClick={onReplayWalkthrough}
            className={`${rowClass} px-4 py-2.5 text-sm font-medium ${isDarkMode ? 'text-slate-200' : 'text-stone-700'}`}
          >
            {t(locale, 'settings_replay_walkthrough')}
          </button>
          <Link
            to="/dictionary"
            className="inline-flex items-center gap-2 rounded-[1.2rem] border border-orange-300 bg-gradient-to-r from-orange-500 to-amber-500 px-4 py-2.5 text-sm font-semibold text-white"
          >
            {t(locale, 'dictionary_title')}
            <ChevronRightIcon className="h-4 w-4" />
          </Link>
        </div>
      </header>

      {knotOfTheDay ? (
        <div className="grid gap-6 xl:grid-cols-[1.25fr_0.95fr]">
          <section className={`${shellClass} overflow-hidden p-5 sm:p-6`}>
            <p className={`text-xs font-semibold uppercase tracking-[0.26em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
              {t(locale, 'knot_of_day_title')}
            </p>
            <div className="mt-4 flex flex-col gap-5 lg:flex-row lg:items-end lg:justify-between">
              <div className="min-w-0">
                <h2 className={`break-words font-serif text-4xl font-semibold tracking-tight sm:text-5xl ${isDarkMode ? 'text-orange-100' : 'text-orange-950'}`}>
                  {displayWord(knotOfTheDay)}
                </h2>
                <p className="mt-2 text-xl font-semibold text-orange-500">{knotOfTheDay.translation}</p>
                <p className={`mt-4 max-w-2xl text-sm leading-7 sm:text-base ${isDarkMode ? 'text-slate-300' : 'text-stone-700'}`}>
                  {knotOfTheDay.sampleUsage || knotOfTheDay.context || t(locale, 'knot_of_day_subtitle')}
                </p>
              </div>
              <button
                onClick={() => setSelectedId(knotOfTheDay.id)}
                className="rounded-[1.2rem] border border-orange-300 bg-orange-500/10 px-4 py-2.5 text-sm font-semibold text-orange-500"
              >
                {t(locale, 'view_details')}
              </button>
            </div>
          </section>

          <section className={`${shellClass} p-5 sm:p-6`}>
            <p className={`text-xs font-semibold uppercase tracking-[0.26em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
              {t(locale, 'add_memory_anchor')}
            </p>
            <div className="mt-4 flex flex-wrap gap-2">
              {contextHints(locale).slice(0, 6).map((hint) => (
                <span key={hint} className={`rounded-full px-3 py-1.5 text-sm ${isDarkMode ? 'bg-white/8 text-slate-200' : 'bg-stone-100 text-stone-700'}`}>
                  {hint}
                </span>
              ))}
            </div>
            <p className={`mt-4 text-sm leading-7 ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>{t(locale, 'hint_memory_anchor')}</p>
          </section>
        </div>
      ) : (
        <section className={`${shellClass} p-10 text-center`}>
          <p className={`text-lg font-medium ${isDarkMode ? 'text-slate-200' : 'text-stone-900'}`}>{t(locale, 'empty_knots')}</p>
          <Link
            to="/add"
            className="mt-5 inline-flex rounded-[1.2rem] border border-orange-300 bg-gradient-to-r from-orange-500 to-amber-500 px-5 py-3 text-sm font-semibold text-white"
          >
            {t(locale, 'add_title')}
          </Link>
        </section>
      )}

      {settings.showRecentPreview && recentEntries.length > 0 && (
        <section className={`${shellClass} mt-6 p-5 sm:p-6`}>
          <div className="mb-4 flex items-center justify-between gap-3">
            <div>
              <h2 className={`text-xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-stone-900'}`}>{t(locale, 'recent_knots')}</h2>
              <p className={`mt-1 text-sm ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>{t(locale, 'preview_mode')}</p>
            </div>
            <Link to="/dictionary" className={`text-sm font-medium ${isDarkMode ? 'text-orange-300' : 'text-orange-600'}`}>
              {t(locale, 'dictionary_title')}
            </Link>
          </div>
          <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
            {recentEntries.map((entry) => (
              <button key={entry.id} onClick={() => setSelectedId(entry.id)} className={`${rowClass} p-4 text-left`}>
                <div className="flex items-start justify-between gap-3">
                  <div className="min-w-0">
                    <p className={`truncate font-semibold ${isDarkMode ? 'text-slate-100' : 'text-stone-900'}`}>{displayWord(entry)}</p>
                    <p className="mt-1 truncate text-sm font-medium text-orange-500">{entry.translation}</p>
                  </div>
                  <span className={`shrink-0 text-xs ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>{formatDate(entry.createdAt, locale)}</span>
                </div>
                <p className={`mt-3 line-clamp-2 text-sm leading-7 ${isDarkMode ? 'text-slate-400' : 'text-stone-600'}`}>
                  {entry.sampleUsage || entry.context || t(locale, 'modal_no_sample')}
                </p>
              </button>
            ))}
          </div>
        </section>
      )}

      <section className={`${shellClass} mt-6 p-5 sm:p-6`}>
        <div className="mb-5 flex flex-col gap-4 xl:flex-row xl:items-end xl:justify-between">
          <div>
            <h2 className={`text-xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-stone-900'}`}>{t(locale, 'all_knots')}</h2>
            <p className={`mt-1 text-sm ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>{t(locale, 'lexicon_stats', { count: filtered.length })}</p>
          </div>

          <div className="flex flex-wrap gap-2">
            {(['date', 'anchor', 'language'] as GroupBy[]).map((mode) => (
              <button
                key={mode}
                onClick={() => setGroupBy(mode)}
                className={`rounded-full border px-3 py-2 text-sm ${
                  groupBy === mode
                    ? 'border-orange-300 bg-orange-500/10 text-orange-500'
                    : isDarkMode
                      ? 'border-white/10 bg-white/5 text-slate-300'
                      : 'border-stone-200 bg-white/75 text-stone-700'
                }`}
              >
                {mode === 'date' ? t(locale, 'by_date') : mode === 'anchor' ? t(locale, 'by_anchor') : t(locale, 'modal_language')}
              </button>
            ))}
          </div>
        </div>

        <div className="grid gap-3 lg:grid-cols-[1fr_16rem]">
          <label className={`flex items-center gap-3 rounded-[1.25rem] border px-4 py-3 ${isDarkMode ? 'border-white/10 bg-slate-950/55' : 'border-stone-200 bg-white/90'}`}>
            <MagnifyingGlassIcon className={`h-5 w-5 ${isDarkMode ? 'text-slate-500' : 'text-stone-400'}`} />
            <input
              value={searchText}
              onChange={(event) => setSearchText(event.target.value)}
              placeholder={t(locale, 'dashboard_search_placeholder')}
              className={`w-full bg-transparent outline-none ${isDarkMode ? 'text-slate-100 placeholder:text-slate-500' : 'text-stone-900 placeholder:text-stone-400'}`}
            />
          </label>
          <label className={`rounded-[1.25rem] border px-4 py-3 ${isDarkMode ? 'border-white/10 bg-slate-950/55 text-slate-100' : 'border-stone-200 bg-white/90 text-stone-900'}`}>
            <select value={languageFilter} onChange={(event) => setLanguageFilter(event.target.value)} className="w-full bg-transparent outline-none">
              <option value="all">{t(locale, 'dashboard_filter_all_languages')}</option>
              {languages.map((language) => (
                <option key={language} value={language}>
                  {learningLanguageLabel(language, locale)}
                </option>
              ))}
            </select>
          </label>
        </div>

        {filtered.length === 0 ? (
          <div className={`${rowClass} mt-5 px-5 py-10 text-center ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>
            {t(locale, 'dashboard_empty_filtered')}
          </div>
        ) : (
          <div className="mt-5 space-y-5">
            {visibleGrouped.map(([group, entries]) => (
              <section key={group}>
                <h3 className={`mb-2 text-xs font-semibold uppercase tracking-[0.24em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>{group}</h3>
                <div className="space-y-2">
                  {entries.map((entry) => (
                    <button key={entry.id} onClick={() => setSelectedId(entry.id)} className={`${rowClass} flex w-full flex-col gap-2 px-4 py-3 text-left sm:flex-row sm:items-center sm:justify-between`}>
                      <div className="min-w-0">
                        <p className={`truncate font-semibold ${isDarkMode ? 'text-slate-100' : 'text-stone-900'}`}>
                          {displayWord(entry)}
                          <span className={`font-normal ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}> · {entry.translation}</span>
                        </p>
                        <p className={`mt-1 truncate text-xs ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                          {learningLanguageLabel(entry.language, locale)} · {getAnchor(entry) === 'No anchor' ? t(locale, 'no_memory_anchor') : getAnchor(entry)}
                        </p>
                      </div>
                      <div className={`text-xs ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>{formatTime(entry.createdAt, locale)}</div>
                    </button>
                  ))}
                </div>
              </section>
            ))}

            {filtered.length > collapsedCount && (
              <button
                onClick={() => setExpandedAllKnots((value) => !value)}
                className={`rounded-[1.2rem] border px-4 py-3 text-sm font-medium ${isDarkMode ? 'border-white/10 text-slate-200' : 'border-stone-200 text-stone-700'}`}
              >
                {expandedAllKnots ? t(locale, 'dashboard_show_less') : t(locale, 'dashboard_show_more', { count: filtered.length - collapsedCount })}
              </button>
            )}
          </div>
        )}
      </section>

      {selected && (
        <KnotDetailModal
          entry={selected}
          onClose={() => setSelectedId(null)}
          onDelete={onDelete}
          onEdit={onEdit}
          onRefreshDetails={onRefreshDetails}
          locale={locale}
          isDarkMode={isDarkMode}
        />
      )}
    </div>
  );
};
