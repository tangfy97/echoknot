import React from 'react';
import { WordEntry } from '../../types';
import { Locale, t } from '../../i18n';
import { formatDate, formatTime, learningLanguageLabel } from '../../lib/uiHelpers';

const glassCard = 'bg-white/55 backdrop-blur-xl border border-white/65 rounded-3xl shadow-sm';

export const KnotDetailModal: React.FC<{ entry: WordEntry; onClose: () => void; onDelete: (id: string) => void; locale: Locale }> = ({
  entry,
  onClose,
  onDelete,
  locale,
}) => {
  return (
    <div className="fixed inset-0 z-50 bg-gray-900/45 backdrop-blur-sm flex items-end md:items-center justify-center p-4">
      <div className={`${glassCard} w-full max-w-2xl p-6 md:p-7 max-h-[85vh] overflow-y-auto`}>
        <div className="flex items-start justify-between gap-4 mb-4">
          <div>
            <h3 className="text-3xl font-bold text-gray-900 tracking-tight">{entry.word}</h3>
            <p className="text-orange-700 font-semibold text-lg mt-1">{entry.translation}</p>
          </div>
          <button onClick={onClose} className="text-gray-500 hover:text-gray-800 text-sm px-3 py-2 rounded-xl hover:bg-white/70 border border-white/70">
            {t(locale, 'modal_close')}
          </button>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 mb-5">
          <div className="bg-white/70 border border-white/70 rounded-2xl p-3.5">
            <p className="text-[11px] uppercase tracking-widest text-gray-500 font-semibold">{t(locale, 'modal_language')}</p>
            <p className="text-gray-900 mt-1">{learningLanguageLabel(entry.language, locale)}</p>
          </div>
          <div className="bg-white/70 border border-white/70 rounded-2xl p-3.5">
            <p className="text-[11px] uppercase tracking-widest text-gray-500 font-semibold">{t(locale, 'modal_captured')}</p>
            <p className="text-gray-900 mt-1">{formatDate(entry.createdAt, locale)} · {formatTime(entry.createdAt, locale)}</p>
          </div>
        </div>

        <div className="space-y-4">
          <div className="bg-white/70 border border-white/70 rounded-2xl p-4">
            <p className="text-[11px] uppercase tracking-widest text-gray-500 font-semibold mb-2">{t(locale, 'modal_usage')}</p>
            <p className="text-gray-800 leading-7">{entry.sampleUsage || t(locale, 'modal_no_sample')}</p>
            {entry.sampleUsageTranslation && <p className="text-sm text-gray-500 mt-2 leading-7">{entry.sampleUsageTranslation}</p>}
          </div>

          <div className="bg-white/70 border border-white/70 rounded-2xl p-4">
            <p className="text-[11px] uppercase tracking-widest text-gray-500 font-semibold mb-2">{t(locale, 'modal_memory_anchor')}</p>
            <p className="text-gray-800 leading-7">{entry.context || t(locale, 'modal_no_anchor')}</p>
          </div>

          {entry.aiExpansion && (
            <div className="bg-white/70 border border-white/70 rounded-2xl p-4">
              <p className="text-[11px] uppercase tracking-widest text-gray-500 font-semibold mb-2">{t(locale, 'modal_ai_context')}</p>
              <p className="text-gray-800 leading-7 mb-2">{entry.aiExpansion.exampleSentence}</p>
              {entry.aiExpansion.etymology && <p className="text-sm text-gray-500 leading-7">{t(locale, 'modal_etymology', { value: entry.aiExpansion.etymology })}</p>}
              {entry.aiExpansion.synonyms.length > 0 && (
                <div className="flex flex-wrap gap-2 mt-3">
                  {entry.aiExpansion.synonyms.map((s) => (
                    <span key={s} className="text-xs px-2.5 py-1 rounded-full border border-gray-200 text-gray-600 bg-white/80">
                      {s}
                    </span>
                  ))}
                </div>
              )}
            </div>
          )}
        </div>

        <div className="mt-6 pt-4 border-t border-gray-100 flex justify-end">
          <button
            onClick={() => {
              onDelete(entry.id);
              onClose();
            }}
            className="px-4 py-2 rounded-xl border border-red-200 text-red-600 hover:bg-red-50 transition-colors"
          >
            {t(locale, 'modal_delete_knot')}
          </button>
        </div>
      </div>
    </div>
  );
};
