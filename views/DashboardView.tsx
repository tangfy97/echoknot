import React, { useMemo, useState } from 'react';
import { TrashIcon, EyeIcon, CalendarDaysIcon, MapPinIcon, XMarkIcon, LinkIcon } from '@heroicons/react/24/outline';
import { WordEntry } from '../types';
import { Locale, t } from '../i18n';
import { formatDate, formatTime, getAnchor, renderBrandAwareText } from '../lib/uiHelpers';
import { InfoHint } from '../components/common/InfoHint';
import { KnotDetailModal } from '../components/words/KnotDetailModal';

const glassCard = 'bg-white/55 backdrop-blur-xl border border-white/65 rounded-3xl shadow-sm';

export const DashboardView: React.FC<{
  vocab: WordEntry[];
  onDelete: (id: string) => void;
  showRecentPreview: boolean;
  showStoryCard: boolean;
  onHideStoryCard: () => void;
  onReplayWalkthrough: () => void;
  locale: Locale;
}> = ({ vocab, onDelete, showRecentPreview, showStoryCard, onHideStoryCard, onReplayWalkthrough, locale }) => {
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [groupBy, setGroupBy] = useState<'date' | 'anchor'>('date');

  const sorted = useMemo(() => [...vocab].sort((a, b) => b.createdAt - a.createdAt), [vocab]);

  const grouped = useMemo(() => {
    const map = new Map<string, WordEntry[]>();
    sorted.forEach((entry) => {
      const rawAnchor = getAnchor(entry);
      const key = groupBy === 'date'
        ? formatDate(entry.createdAt, locale)
        : (rawAnchor === 'No anchor' ? t(locale, 'no_memory_anchor') : rawAnchor);
      const prev = map.get(key) || [];
      prev.push(entry);
      map.set(key, prev);
    });
    return Array.from(map.entries());
  }, [sorted, groupBy, locale]);

  const selected = sorted.find((v) => v.id === selectedId);
  const recentPreview = sorted.slice(0, 3);

  return (
    <div className="pb-28 pt-10 px-6 md:px-8 max-w-4xl mx-auto">
      <header className="mb-8">
        <h1 className="text-4xl md:text-5xl font-bold text-gray-900 serif tracking-tight">{t(locale, 'header_home_title')}</h1>
        <p className="text-gray-500 text-sm md:text-base mt-2 leading-7">{t(locale, 'header_home_subtitle', { count: vocab.length })}</p>
      </header>

      {showStoryCard && (
        <section className={`${glassCard} p-5 md:p-6 mb-6`}>
          <div className="flex items-start justify-between gap-3">
            <div>
              <h2 className="text-2xl font-semibold text-gray-900 mb-2">{t(locale, 'story_title')}</h2>
              <p className="text-gray-700 leading-8 text-sm md:text-base">
                {renderBrandAwareText(t(locale, 'story_body', { brand: 'Echoknot' }))}
              </p>
            </div>
            <button onClick={onHideStoryCard} className="p-2 rounded-xl border border-gray-200 text-gray-500 hover:bg-white/80">
              <XMarkIcon className="w-5 h-5" />
            </button>
          </div>
          <div className="mt-4">
            <button onClick={onReplayWalkthrough} className="px-4 py-2 rounded-xl border border-gray-200 text-sm text-gray-700 hover:bg-white/70 transition-colors">
              {t(locale, 'story_replay')}
            </button>
          </div>
        </section>
      )}

      {vocab.length === 0 ? (
        <div className={`flex flex-col items-center justify-center py-20 text-center px-8 ${glassCard}`}>
          <div className="w-20 h-20 bg-white/80 rounded-full flex items-center justify-center mb-5 border border-white/80">
            <LinkIcon className="w-10 h-10 text-gray-400" />
          </div>
          <p className="text-lg text-gray-700 leading-8">{t(locale, 'empty_knots')}</p>
        </div>
      ) : (
        <div className="space-y-6">
          {showRecentPreview && recentPreview.length > 0 && (
            <section className={`${glassCard} p-5 md:p-6`}>
              <div className="flex items-center justify-between mb-4">
                <h2 className="text-xl font-semibold text-gray-900">{t(locale, 'recent_knots')}</h2>
                <div className="flex items-center gap-2 text-xs text-gray-500">
                  {t(locale, 'preview_mode')}
                  <InfoHint label={t(locale, 'recent_knots')} text={t(locale, 'hint_recent_knots')} />
                </div>
              </div>
              <div className="space-y-3">
                {recentPreview.map((entry) => (
                  <button
                    key={entry.id}
                    onClick={() => setSelectedId(entry.id)}
                    className="w-full text-left rounded-2xl border border-white/70 bg-white/70 p-4 hover:bg-white/85 transition-colors"
                  >
                    <div className="flex items-center justify-between gap-2">
                      <div>
                        <p className="text-gray-900 font-semibold">{entry.word}</p>
                        <p className="text-orange-700 text-sm">{entry.translation}</p>
                      </div>
                      <p className="text-xs text-gray-500">{formatDate(entry.createdAt, locale)}</p>
                    </div>
                    {entry.sampleUsage && <p className="mt-2 text-sm text-gray-600 leading-6">{entry.sampleUsage}</p>}
                  </button>
                ))}
              </div>
            </section>
          )}

          <section className={`${glassCard} p-5 md:p-6`}>
            <div data-tour="all-knots-card" className="hidden" />
            <div className="flex flex-wrap gap-2 items-center justify-between mb-4">
              <h2 className="text-xl font-semibold text-gray-900 flex items-center gap-2">
                {t(locale, 'all_knots')}
                <InfoHint label={t(locale, 'all_knots')} text={t(locale, 'hint_all_knots')} />
              </h2>
              <div className="flex items-center gap-2">
                <button
                  onClick={() => setGroupBy('date')}
                  className={`px-3 py-2 rounded-xl border text-sm transition-colors ${groupBy === 'date' ? 'bg-orange-50 text-orange-700 border-orange-200' : 'border-gray-200 text-gray-600 hover:bg-white/70'}`}
                >
                  <CalendarDaysIcon className="w-4 h-4 inline mr-1" />
                  {t(locale, 'by_date')}
                </button>
                <button
                  onClick={() => setGroupBy('anchor')}
                  className={`px-3 py-2 rounded-xl border text-sm transition-colors ${groupBy === 'anchor' ? 'bg-orange-50 text-orange-700 border-orange-200' : 'border-gray-200 text-gray-600 hover:bg-white/70'}`}
                >
                  <MapPinIcon className="w-4 h-4 inline mr-1" />
                  {t(locale, 'by_anchor')}
                </button>
              </div>
            </div>

            <div className="space-y-5">
              {grouped.map(([group, entries]) => (
                <div key={group}>
                  <h3 className="text-sm font-semibold text-gray-500 uppercase tracking-widest mb-2">{group}</h3>
                  <div className="space-y-2">
                    {entries.map((entry) => (
                      <div key={entry.id} className="border border-white/75 bg-white/70 rounded-2xl px-4 py-3 flex items-center justify-between gap-4 hover:bg-white/85 transition-colors">
                        <button onClick={() => setSelectedId(entry.id)} className="flex-1 text-left min-w-0">
                          <p className="text-gray-900 font-semibold truncate">{entry.word} <span className="text-gray-500 font-normal">· {entry.translation}</span></p>
                          <p className="text-xs text-gray-500 mt-1 truncate">{entry.context || t(locale, 'no_memory_anchor')} · {formatTime(entry.createdAt, locale)}</p>
                        </button>
                        <div className="flex items-center gap-1">
                          <button
                            onClick={() => setSelectedId(entry.id)}
                            className="p-2 rounded-xl border border-gray-200 text-gray-600 hover:bg-white"
                            title={t(locale, 'view_details')}
                          >
                            <EyeIcon className="w-4 h-4" />
                          </button>
                          <button
                            onClick={() => onDelete(entry.id)}
                            className="p-2 rounded-xl border border-gray-200 text-gray-500 hover:text-red-600 hover:border-red-200 hover:bg-red-50"
                            title={t(locale, 'delete')}
                          >
                            <TrashIcon className="w-4 h-4" />
                          </button>
                        </div>
                      </div>
                    ))}
                  </div>
                </div>
              ))}
            </div>
          </section>
        </div>
      )}

      {selected && <KnotDetailModal entry={selected} onClose={() => setSelectedId(null)} onDelete={onDelete} locale={locale} />}
    </div>
  );
};
