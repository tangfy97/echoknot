import React, { useDeferredValue, useMemo, useState } from 'react';
import { EyeIcon, FireIcon, FunnelIcon, MagnifyingGlassIcon, TrashIcon } from '@heroicons/react/24/outline';
import { Locale, t } from '../i18n';
import { formatDate, formatTime, getAnchor, learningLanguageLabel } from '../lib/uiHelpers';
import { AppSettings, WordEntry } from '../types';
import { KnotDetailModal } from '../components/words/KnotDetailModal';

type GroupBy = 'date' | 'anchor' | 'language';

export const DashboardView: React.FC<{
  vocab: WordEntry[];
  settings: AppSettings;
  hasStreakToday: boolean;
  onDelete: (id: string) => void;
  onReplayWalkthrough: () => void;
  locale: Locale;
  isDarkMode: boolean;
}> = ({ vocab, settings, hasStreakToday, onDelete, onReplayWalkthrough, locale, isDarkMode }) => {
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [groupBy, setGroupBy] = useState<GroupBy>('date');
  const [languageFilter, setLanguageFilter] = useState<string>('all');
  const [searchText, setSearchText] = useState('');
  const [expandedAllKnots, setExpandedAllKnots] = useState(false);
  const deferredSearchText = useDeferredValue(searchText);

  const shellClass = isDarkMode
    ? 'rounded-[1.75rem] border border-white/10 bg-white/5'
    : 'rounded-[1.75rem] border border-white/80 bg-white/72 shadow-[0_24px_60px_-34px_rgba(15,23,42,0.3)]';

  const ordered = useMemo(() => [...vocab].sort((a, b) => b.createdAt - a.createdAt), [vocab]);
  const selected = ordered.find((entry) => entry.id === selectedId) ?? null;
  const knotOfTheDay = ordered[0] ?? null;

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
      const existing = map.get(key) || [];
      existing.push(entry);
      map.set(key, existing);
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
      if (slice.length) next.push([group, slice]);
      remaining -= slice.length;
    }

    return next;
  }, [expandedAllKnots, grouped, settings.allKnotsCollapsedCount]);

  const recentEntries = ordered.slice(0, Math.max(1, settings.recentKnotsVisibleCount));
  const languages = Array.from(new Set(ordered.map((entry) => entry.language)));
  const collapsedCount = visibleGrouped.reduce((count, [, entries]) => count + entries.length, 0);

  return (
    <div className="mx-auto max-w-5xl px-6 pb-28 pt-10 md:px-8">
      <header className="mb-8 flex flex-col gap-3 md:flex-row md:items-end md:justify-between">
        <div>
          <h1 className={`text-4xl font-bold tracking-tight md:text-5xl ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{t(locale, 'header_home_title')}</h1>
          <p className={`mt-2 max-w-2xl text-sm leading-7 md:text-base ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>
            {t(locale, 'header_home_subtitle', { count: vocab.length })}
          </p>
          <p className={`mt-3 inline-flex items-center gap-2 rounded-full px-3 py-1.5 text-sm ${isDarkMode ? 'bg-orange-500/10 text-orange-300' : 'bg-orange-500/10 text-orange-700'}`}>
            <FireIcon className="h-4 w-4" />
            {settings.streakCount > 0
              ? t(locale, 'streak_label', { count: settings.streakCount })
              : t(locale, 'streak_start')}
            <span className={isDarkMode ? 'text-slate-500' : 'text-slate-500'}>
              {settings.streakCount > 0
                ? hasStreakToday
                  ? t(locale, 'streak_today_done')
                  : t(locale, 'streak_today_goal')
                : ''}
            </span>
          </p>
        </div>
        <button
          onClick={onReplayWalkthrough}
          className={`self-start rounded-2xl border px-4 py-2.5 text-sm transition-colors ${isDarkMode ? 'border-white/10 text-slate-300 hover:bg-white/5' : 'border-slate-200 text-slate-700 hover:bg-white'}`}
        >
          {t(locale, 'settings_replay_walkthrough')}
        </button>
      </header>

      {knotOfTheDay && (
        <section className={`${shellClass} mb-6 overflow-hidden p-6`}>
          <div className="flex flex-col gap-5 md:flex-row md:items-start md:justify-between">
            <div className="max-w-2xl">
              <p className={`text-xs font-semibold uppercase tracking-[0.24em] ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{t(locale, 'knot_of_day_title')}</p>
              <h2 className={`mt-2 text-3xl font-bold tracking-tight ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{knotOfTheDay.word}</h2>
              <p className="mt-2 text-lg font-semibold text-orange-500">{knotOfTheDay.translation}</p>
              <p className={`mt-3 max-w-xl text-sm leading-7 ${isDarkMode ? 'text-slate-400' : 'text-slate-600'}`}>
                {knotOfTheDay.sampleUsage || knotOfTheDay.context || t(locale, 'knot_of_day_subtitle')}
              </p>
            </div>
            <button
              onClick={() => setSelectedId(knotOfTheDay.id)}
              className="rounded-2xl border border-orange-300 bg-gradient-to-r from-orange-500 to-amber-500 px-4 py-2.5 font-semibold text-white"
            >
              {t(locale, 'view_details')}
            </button>
          </div>
        </section>
      )}

      {settings.showRecentPreview && recentEntries.length > 0 && (
        <section className={`${shellClass} mb-6 p-6`}>
          <div className="mb-4 flex items-center justify-between">
            <h2 className={`text-xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{t(locale, 'recent_knots')}</h2>
            <p className={`text-xs uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{t(locale, 'preview_mode')}</p>
          </div>
          <div className="grid gap-3 md:grid-cols-2">
            {recentEntries.map((entry) => (
              <button
                key={entry.id}
                onClick={() => setSelectedId(entry.id)}
                className={`rounded-[1.4rem] border p-4 text-left transition-colors ${
                  isDarkMode ? 'border-white/10 bg-white/5 hover:bg-white/10' : 'border-white/80 bg-white/78 hover:bg-white'
                }`}
              >
                <div className="flex items-start justify-between gap-3">
                  <div>
                    <p className={`font-semibold ${isDarkMode ? 'text-slate-100' : 'text-slate-900'}`}>{entry.word}</p>
                    <p className="mt-1 text-sm font-medium text-orange-500">{entry.translation}</p>
                  </div>
                  <span className={`text-xs ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{formatDate(entry.createdAt, locale)}</span>
                </div>
                <p className={`mt-3 line-clamp-2 text-sm leading-7 ${isDarkMode ? 'text-slate-400' : 'text-slate-600'}`}>
                  {entry.sampleUsage || entry.context || t(locale, 'modal_no_sample')}
                </p>
              </button>
            ))}
          </div>
        </section>
      )}

      <section className={`${shellClass} p-6`}>
        <div className="mb-5 flex flex-col gap-4">
          <div className="flex flex-col gap-3 md:flex-row md:items-end md:justify-between">
            <div>
              <h2 className={`text-xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{t(locale, 'all_knots')}</h2>
              <p className={`mt-1 text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{t(locale, 'lexicon_stats', { count: filtered.length })}</p>
            </div>
            <div className="flex flex-wrap gap-2">
              {(['date', 'anchor', 'language'] as GroupBy[]).map((mode) => (
                <button
                  key={mode}
                  onClick={() => setGroupBy(mode)}
                  className={`rounded-full border px-3 py-2 text-sm transition-colors ${
                    groupBy === mode
                      ? 'border-orange-300 bg-orange-500/10 text-orange-500'
                      : isDarkMode
                        ? 'border-white/10 text-slate-300 hover:bg-white/5'
                        : 'border-slate-200 text-slate-700 hover:bg-slate-50'
                  }`}
                >
                  {mode === 'date' ? t(locale, 'by_date') : mode === 'anchor' ? t(locale, 'by_anchor') : t(locale, 'modal_language')}
                </button>
              ))}
            </div>
          </div>

          <div className="grid gap-3 md:grid-cols-[1.4fr_auto]">
            <label className={`flex items-center gap-3 rounded-2xl border px-4 py-3 ${isDarkMode ? 'border-white/10 bg-white/5' : 'border-slate-200 bg-white/75'}`}>
              <MagnifyingGlassIcon className={`h-5 w-5 ${isDarkMode ? 'text-slate-500' : 'text-slate-400'}`} />
              <input
                value={searchText}
                onChange={(event) => setSearchText(event.target.value)}
                placeholder="Search knots, meanings, anchors"
                className={`w-full bg-transparent outline-none ${isDarkMode ? 'text-slate-100 placeholder:text-slate-500' : 'text-slate-900 placeholder:text-slate-400'}`}
              />
            </label>
            <label className={`flex items-center gap-3 rounded-2xl border px-4 py-3 ${isDarkMode ? 'border-white/10 bg-white/5' : 'border-slate-200 bg-white/75'}`}>
              <FunnelIcon className={`h-5 w-5 ${isDarkMode ? 'text-slate-500' : 'text-slate-400'}`} />
              <select
                value={languageFilter}
                onChange={(event) => setLanguageFilter(event.target.value)}
                className="w-full bg-transparent outline-none"
              >
                <option value="all">All languages</option>
                {languages.map((language) => (
                  <option key={language} value={language}>
                    {learningLanguageLabel(language, locale)}
                  </option>
                ))}
              </select>
            </label>
          </div>
        </div>

        {filtered.length === 0 ? (
          <div className={`rounded-[1.5rem] border px-5 py-10 text-center ${isDarkMode ? 'border-white/10 bg-white/5 text-slate-400' : 'border-slate-200 bg-slate-50 text-slate-500'}`}>
            No knots match the current filters.
          </div>
        ) : (
          <div className="space-y-5">
            {visibleGrouped.map(([group, entries]) => (
              <div key={group}>
                <h3 className={`mb-2 text-xs font-semibold uppercase tracking-[0.24em] ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{group}</h3>
                <div className="space-y-2">
                  {entries.map((entry) => (
                    <div
                      key={entry.id}
                      className={`flex items-center gap-3 rounded-[1.35rem] border px-4 py-3 ${isDarkMode ? 'border-white/10 bg-white/5' : 'border-white/80 bg-white/78'}`}
                    >
                      <button onClick={() => setSelectedId(entry.id)} className="min-w-0 flex-1 text-left">
                        <p className={`truncate font-semibold ${isDarkMode ? 'text-slate-100' : 'text-slate-900'}`}>
                          {entry.word}
                          <span className={`font-normal ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}> · {entry.translation}</span>
                        </p>
                        <p className={`mt-1 truncate text-xs ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>
                          {learningLanguageLabel(entry.language, locale)} · {entry.context || t(locale, 'no_memory_anchor')} · {formatTime(entry.createdAt, locale)}
                        </p>
                      </button>
                      <button
                        onClick={() => setSelectedId(entry.id)}
                        className={`rounded-xl border p-2 ${isDarkMode ? 'border-white/10 text-slate-300 hover:bg-white/5' : 'border-slate-200 text-slate-700 hover:bg-slate-50'}`}
                      >
                        <EyeIcon className="h-4 w-4" />
                      </button>
                      <button
                        onClick={() => onDelete(entry.id)}
                        className="rounded-xl border border-red-300/40 p-2 text-red-400 transition-colors hover:bg-red-500/10"
                      >
                        <TrashIcon className="h-4 w-4" />
                      </button>
                    </div>
                  ))}
                </div>
              </div>
            ))}

            {filtered.length > collapsedCount && (
              <button
                onClick={() => setExpandedAllKnots((value) => !value)}
                className={`w-full rounded-2xl border px-4 py-3 text-sm transition-colors ${isDarkMode ? 'border-white/10 text-slate-300 hover:bg-white/5' : 'border-slate-200 text-slate-700 hover:bg-slate-50'}`}
              >
                {expandedAllKnots ? 'Show less' : `Show all ${filtered.length} knots`}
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
          locale={locale}
          isDarkMode={isDarkMode}
        />
      )}
    </div>
  );
};
