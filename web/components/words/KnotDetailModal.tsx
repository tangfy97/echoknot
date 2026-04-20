import React from 'react';
import { Locale, t } from '../../i18n';
import { grammarItems, learningLanguageLabel, relativeTimeLabel } from '../../lib/uiHelpers';
import { WordEntry } from '../../types';

export const KnotDetailModal: React.FC<{
  entry: WordEntry;
  onClose: () => void;
  onDelete: (id: string) => void;
  locale: Locale;
  isDarkMode: boolean;
}> = ({ entry, onClose, onDelete, locale, isDarkMode }) => {
  const cardClass = isDarkMode
    ? 'w-full max-w-2xl max-h-[88vh] overflow-y-auto rounded-[2rem] border border-white/10 bg-slate-900/94 p-6 shadow-2xl shadow-black/40'
    : 'w-full max-w-2xl max-h-[88vh] overflow-y-auto rounded-[2rem] border border-white/80 bg-white/92 p-6 shadow-[0_28px_80px_-34px_rgba(15,23,42,0.35)]';
  const sectionClass = isDarkMode
    ? 'rounded-[1.4rem] border border-white/10 bg-white/5 p-4'
    : 'rounded-[1.4rem] border border-white/75 bg-white/70 p-4';
  const effectiveGrammar = entry.grammar ?? entry.aiExpansion?.grammar;

  return (
    <div className="fixed inset-0 z-[65] flex items-end justify-center bg-slate-950/50 p-4 backdrop-blur-md md:items-center">
      <div className={cardClass}>
        <div className="mb-5 flex items-start justify-between gap-4">
          <div>
            <p className={`text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{learningLanguageLabel(entry.language, locale)}</p>
            <h3 className={`mt-1 text-3xl font-bold tracking-tight ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{entry.word}</h3>
            <p className="mt-1 text-lg font-semibold text-orange-500">{entry.translation}</p>
          </div>
          <button
            onClick={onClose}
            className={`rounded-2xl border px-3 py-2 text-sm ${isDarkMode ? 'border-white/10 text-slate-300 hover:bg-white/5' : 'border-slate-200 text-slate-700 hover:bg-slate-50'}`}
          >
            {t(locale, 'modal_close')}
          </button>
        </div>

        <div className="mb-5 grid gap-3 sm:grid-cols-2">
          <div className={sectionClass}>
            <p className={`text-[11px] font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{t(locale, 'modal_captured')}</p>
            <p className={`mt-2 ${isDarkMode ? 'text-slate-100' : 'text-slate-900'}`}>{relativeTimeLabel(entry.createdAt, locale)}</p>
          </div>
          <div className={sectionClass}>
            <p className={`text-[11px] font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>Tags</p>
            <div className="mt-2 flex flex-wrap gap-2">
              {entry.tags.length ? entry.tags.map((tag) => (
                <span key={tag} className={`rounded-full px-2.5 py-1 text-xs ${isDarkMode ? 'bg-white/10 text-slate-300' : 'bg-slate-100 text-slate-600'}`}>
                  {tag}
                </span>
              )) : <span className={isDarkMode ? 'text-slate-400' : 'text-slate-500'}>No tags</span>}
            </div>
          </div>
        </div>

        <div className="space-y-4">
          <section className={sectionClass}>
            <p className={`mb-2 text-[11px] font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{t(locale, 'modal_usage')}</p>
            <p className={`leading-7 ${isDarkMode ? 'text-slate-200' : 'text-slate-800'}`}>{entry.sampleUsage || t(locale, 'modal_no_sample')}</p>
            {entry.sampleUsageTranslation && (
              <p className={`mt-3 leading-7 ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{entry.sampleUsageTranslation}</p>
            )}
          </section>

          <section className={sectionClass}>
            <p className={`mb-2 text-[11px] font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{t(locale, 'modal_memory_anchor')}</p>
            <p className={`leading-7 ${isDarkMode ? 'text-slate-200' : 'text-slate-800'}`}>{entry.context || t(locale, 'modal_no_anchor')}</p>
          </section>

          {effectiveGrammar && (
            <section className={sectionClass}>
              <p className={`mb-3 text-[11px] font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>Grammar & forms</p>
              <div className="grid gap-2 sm:grid-cols-2">
                {grammarItems(effectiveGrammar).map((item) => (
                  <div key={`${item.label}-${item.value}`} className={`rounded-2xl border px-3 py-2 ${isDarkMode ? 'border-white/10 bg-white/5' : 'border-slate-200 bg-white/80'}`}>
                    <p className={`text-xs ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{item.label}</p>
                    <p className={`mt-1 font-medium ${isDarkMode ? 'text-slate-100' : 'text-slate-900'}`}>{item.value}</p>
                  </div>
                ))}
              </div>
            </section>
          )}

          {entry.aiExpansion && (
            <section className={sectionClass}>
              <p className={`mb-2 text-[11px] font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{t(locale, 'modal_ai_context')}</p>
              <p className={`leading-7 ${isDarkMode ? 'text-slate-200' : 'text-slate-800'}`}>{entry.aiExpansion.exampleSentence}</p>
              {entry.aiExpansion.etymology && (
                <p className={`mt-3 text-sm leading-7 ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>
                  {t(locale, 'modal_etymology', { value: entry.aiExpansion.etymology })}
                </p>
              )}
              {entry.aiExpansion.synonyms.length > 0 && (
                <div className="mt-3 flex flex-wrap gap-2">
                  {entry.aiExpansion.synonyms.map((synonym) => (
                    <span key={synonym} className={`rounded-full px-2.5 py-1 text-xs ${isDarkMode ? 'bg-white/10 text-slate-300' : 'bg-slate-100 text-slate-600'}`}>
                      {synonym}
                    </span>
                  ))}
                </div>
              )}
            </section>
          )}
        </div>

        <div className="mt-6 flex justify-end border-t border-white/10 pt-4">
          <button
            onClick={() => {
              onDelete(entry.id);
              onClose();
            }}
            className="rounded-2xl border border-red-300/40 px-4 py-2 text-red-400 transition-colors hover:bg-red-500/10"
          >
            {t(locale, 'modal_delete_knot')}
          </button>
        </div>
      </div>
    </div>
  );
};
