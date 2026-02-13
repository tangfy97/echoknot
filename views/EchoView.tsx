import React, { useMemo, useState } from 'react';
import { WordEntry } from '../types';
import { Locale, t } from '../i18n';
import { generateEchoStory, isQuotaExceededError } from '../services/geminiService';
import { formatDate, getAnchor, renderStoryContent, splitEchoStory } from '../lib/uiHelpers';
import { InfoHint } from '../components/common/InfoHint';

const glassCard = 'bg-white/55 backdrop-blur-xl border border-white/65 rounded-3xl shadow-sm';

export const EchoView: React.FC<{
  vocab: WordEntry[];
  aiQuotaExceeded: boolean;
  onQuotaExceeded: () => void;
  targetLanguage: string;
  locale: Locale;
}> = ({ vocab, aiQuotaExceeded, onQuotaExceeded, targetLanguage, locale }) => {
  const [story, setStory] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);
  const [selected, setSelected] = useState<Set<string>>(new Set());

  const sorted = useMemo(() => [...vocab].sort((a, b) => b.createdAt - a.createdAt), [vocab]);
  const selectedWords = sorted.filter((v) => selected.has(v.id));
  const selectedTerms = useMemo(() => selectedWords.map((w) => w.word), [selectedWords]);
  const parsedStory = useMemo(() => (story ? splitEchoStory(story) : null), [story]);

  const topAnchors = useMemo(() => {
    const counts = new Map<string, number>();
    sorted.forEach((v) => {
      const anchor = getAnchor(v);
      if (anchor === 'No anchor') return;
      counts.set(anchor, (counts.get(anchor) || 0) + 1);
    });
    return Array.from(counts.entries())
      .sort((a, b) => b[1] - a[1])
      .slice(0, 3)
      .map(([anchor]) => anchor);
  }, [sorted]);

  const toggleSelection = (id: string) => {
    setSelected((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  };

  const selectRecent = () => setSelected(new Set(sorted.slice(0, 5).map((v) => v.id)));

  const selectYesterday = () => {
    const now = new Date();
    const y = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1);
    const yStart = y.getTime();
    const yEnd = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
    const ids = sorted.filter((v) => v.createdAt >= yStart && v.createdAt < yEnd).map((v) => v.id);
    setSelected(new Set(ids));
  };

  const selectRandom = () => {
    const pool = [...sorted];
    const picked: string[] = [];
    while (pool.length > 0 && picked.length < 5) {
      const idx = Math.floor(Math.random() * pool.length);
      picked.push(pool[idx].id);
      pool.splice(idx, 1);
    }
    setSelected(new Set(picked));
  };

  const selectByAnchor = (anchor: string) => {
    const ids = sorted.filter((v) => getAnchor(v) === anchor).slice(0, 8).map((v) => v.id);
    setSelected(new Set(ids));
  };

  const generate = async () => {
    if (aiQuotaExceeded || selectedWords.length < 3) return;
    setLoading(true);
    const promptWords = selectedWords.slice(0, 8);

    try {
      const res = await generateEchoStory(promptWords, targetLanguage);
      setStory(res);
    } catch (e) {
      if (isQuotaExceededError(e)) {
        onQuotaExceeded();
        setStory(t(locale, 'echo_story_paused'));
      } else {
        setStory(t(locale, 'echo_story_failed'));
      }
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="px-6 md:px-8 pt-10 pb-28 max-w-4xl mx-auto">
      <header className="mb-8">
        <h1 className="text-4xl md:text-5xl font-bold text-gray-900 serif tracking-tight">{t(locale, 'echo_title')}</h1>
        <p className="text-gray-500 text-sm md:text-base mt-2 leading-7">{t(locale, 'echo_subtitle')}</p>
      </header>

      <section className={`${glassCard} p-5 md:p-6 mb-5`}>
        <div data-tour="echo-quick-select" className="hidden" />
        <h2 className="text-xl font-semibold text-gray-900 mb-3 flex items-center gap-2">
          {t(locale, 'echo_quick_select')}
          <InfoHint label={t(locale, 'echo_quick_select')} text={t(locale, 'hint_quick_select')} />
        </h2>
        <div className="flex flex-wrap gap-2">
          <button onClick={selectRecent} className="px-3 py-2 rounded-xl border border-gray-200 text-sm text-gray-700 hover:bg-white/80">{t(locale, 'echo_recent5')}</button>
          <button onClick={selectYesterday} className="px-3 py-2 rounded-xl border border-gray-200 text-sm text-gray-700 hover:bg-white/80">{t(locale, 'echo_yesterday')}</button>
          <button onClick={selectRandom} className="px-3 py-2 rounded-xl border border-gray-200 text-sm text-gray-700 hover:bg-white/80">{t(locale, 'echo_random5')}</button>
          <button onClick={() => setSelected(new Set())} className="px-3 py-2 rounded-xl border border-gray-200 text-sm text-gray-700 hover:bg-white/80">{t(locale, 'echo_clear')}</button>
          {topAnchors.map((anchor) => (
            <button key={anchor} onClick={() => selectByAnchor(anchor)} className="px-3 py-2 rounded-xl border border-orange-200 bg-orange-50 text-sm text-orange-800 hover:bg-orange-100">
              {t(locale, 'echo_anchor_prefix', { anchor })}
            </button>
          ))}
        </div>
      </section>

      <section className={`${glassCard} p-5 md:p-6 mb-5`}>
        <div className="flex items-center justify-between mb-3">
          <h2 className="text-xl font-semibold text-gray-900">{t(locale, 'echo_choose_knots')}</h2>
          <p className="text-sm text-gray-500">{t(locale, 'echo_selected_count', { count: selectedWords.length })}</p>
        </div>

        <div className="max-h-[300px] overflow-y-auto space-y-2 pr-1">
          {sorted.map((entry) => {
            const isChecked = selected.has(entry.id);
            return (
              <button
                key={entry.id}
                onClick={() => toggleSelection(entry.id)}
                className={`w-full text-left border rounded-2xl px-4 py-3 transition-colors ${isChecked ? 'border-orange-300 bg-orange-50' : 'border-white/75 bg-white/65 hover:bg-white/85'}`}
              >
                <p className="font-semibold text-gray-900">{entry.word} <span className="font-normal text-gray-600">· {entry.translation}</span></p>
                <p className="text-xs text-gray-500 mt-1">{formatDate(entry.createdAt, locale)} · {(getAnchor(entry) === 'No anchor' ? t(locale, 'no_memory_anchor') : getAnchor(entry))}</p>
              </button>
            );
          })}
        </div>
      </section>

      <section className={`${glassCard} p-5 md:p-6`}>
        <button
          onClick={generate}
          disabled={aiQuotaExceeded || loading || selectedWords.length < 3}
          className={`w-full px-8 py-4 rounded-2xl font-semibold border transition-all duration-200 ${
            aiQuotaExceeded || selectedWords.length < 3
              ? 'bg-gray-300 border-gray-300 text-gray-500 cursor-not-allowed'
              : 'bg-orange-500 border-orange-400 text-white hover:bg-orange-600'
          }`}
        >
          {loading ? t(locale, 'echo_weaving') : t(locale, 'echo_generate')}
        </button>
        <p className="text-xs text-gray-500 mt-2 leading-6">{t(locale, 'echo_min_rule')}</p>

        {parsedStory && (
          <div className="mt-5 space-y-4">
            <div className="p-5 rounded-2xl border border-white/75 bg-white/75">
              <p className="text-xs uppercase tracking-widest text-gray-500 font-semibold mb-2">{t(locale, 'echo_story_heading')}</p>
              <div className="serif text-[1.02rem]">{renderStoryContent(parsedStory.source, selectedTerms)}</div>
            </div>

            {parsedStory.english && (
              <div className="p-5 rounded-2xl border border-gray-200 bg-gray-50/85">
                <p className="text-xs uppercase tracking-widest text-gray-500 font-semibold mb-2">{t(locale, 'echo_english_heading')}</p>
                <div className="text-[0.98rem]">{renderStoryContent(parsedStory.english)}</div>
              </div>
            )}
          </div>
        )}
      </section>
    </div>
  );
};
