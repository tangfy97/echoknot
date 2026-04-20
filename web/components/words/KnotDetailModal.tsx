import React, { useMemo, useState } from 'react';
import { ArrowPathIcon, PencilSquareIcon, XMarkIcon } from '@heroicons/react/24/outline';
import { Locale, t } from '../../i18n';
import { contextHints, displayWord, grammarItems, learningLanguageLabel, relativeTimeLabel, wordPartOfSpeechLabel } from '../../lib/uiHelpers';
import { WordEntry } from '../../types';

type WordDraft = Omit<WordEntry, 'id' | 'createdAt' | 'aiExpansion'>;

export const KnotDetailModal: React.FC<{
  entry: WordEntry;
  onClose: () => void;
  onDelete: (id: string) => void;
  onEdit?: (id: string, draft: WordDraft) => void;
  onRefreshDetails?: (id: string) => Promise<WordEntry>;
  locale: Locale;
  isDarkMode: boolean;
}> = ({ entry, onClose, onDelete, onEdit, onRefreshDetails, locale, isDarkMode }) => {
  const [currentEntry, setCurrentEntry] = useState(entry);
  const [isEditing, setIsEditing] = useState(false);
  const [isRefreshing, setIsRefreshing] = useState(false);
  const [draft, setDraft] = useState<WordDraft>({
    word: entry.word,
    translation: entry.translation,
    sampleUsage: entry.sampleUsage,
    sampleUsageTranslation: entry.sampleUsageTranslation,
    context: entry.context,
    language: entry.language,
    tags: entry.tags,
    grammar: entry.grammar ?? entry.aiExpansion?.grammar,
  });
  const [tagInput, setTagInput] = useState('');

  const cardClass = isDarkMode
    ? 'w-full max-w-3xl max-h-[92vh] overflow-y-auto rounded-[2rem] border border-white/10 bg-slate-900/94 p-5 shadow-2xl shadow-black/40 sm:p-6'
    : 'w-full max-w-3xl max-h-[92vh] overflow-y-auto rounded-[2rem] border border-white/80 bg-white/92 p-5 shadow-[0_28px_80px_-34px_rgba(15,23,42,0.28)] sm:p-6';
  const sectionClass = isDarkMode
    ? 'rounded-[1.35rem] border border-white/10 bg-white/5 p-4'
    : 'rounded-[1.35rem] border border-stone-200/80 bg-white/80 p-4';
  const inputClass = isDarkMode
    ? 'w-full rounded-[1rem] border border-white/10 bg-slate-950/55 px-3.5 py-3 text-slate-100 outline-none placeholder:text-slate-500'
    : 'w-full rounded-[1rem] border border-stone-200 bg-white px-3.5 py-3 text-stone-900 outline-none placeholder:text-stone-400';

  const effectiveGrammar = currentEntry.grammar ?? currentEntry.aiExpansion?.grammar;
  const detailGrammar = useMemo(() => grammarItems(effectiveGrammar, locale), [effectiveGrammar, locale]);

  const applyHint = (hint: string) => {
    setDraft((prev) => {
      const context = prev.context?.trim();
      if (!context) return { ...prev, context: hint };
      if (context.includes(hint)) return prev;
      return { ...prev, context: `${context} · ${hint}` };
    });
  };

  const addTag = () => {
    const nextTag = tagInput.trim();
    if (!nextTag) return;
    setDraft((prev) => ({ ...prev, tags: Array.from(new Set([...prev.tags, nextTag])) }));
    setTagInput('');
  };

  const handleSave = () => {
    if (!draft.word.trim()) return;
    onEdit?.(currentEntry.id, {
      ...draft,
      word: draft.word.trim(),
      translation: draft.translation.trim(),
      tags: draft.tags,
      grammar: draft.grammar,
    });
    const nextEntry: WordEntry = {
      ...currentEntry,
      ...draft,
      word: draft.word.trim(),
      translation: draft.translation.trim() || '...',
      sampleUsage: draft.sampleUsage?.trim() || undefined,
      sampleUsageTranslation: draft.sampleUsageTranslation?.trim() || undefined,
      context: draft.context?.trim() || undefined,
      tags: draft.tags,
      grammar: draft.grammar,
    };
    setCurrentEntry(nextEntry);
    setIsEditing(false);
  };

  const handleRefresh = async () => {
    if (!onRefreshDetails) return;
    setIsRefreshing(true);
    try {
      const refreshed = await onRefreshDetails(currentEntry.id);
      setCurrentEntry(refreshed);
      setDraft({
        word: refreshed.word,
        translation: refreshed.translation,
        sampleUsage: refreshed.sampleUsage,
        sampleUsageTranslation: refreshed.sampleUsageTranslation,
        context: refreshed.context,
        language: refreshed.language,
        tags: refreshed.tags,
        grammar: refreshed.grammar ?? refreshed.aiExpansion?.grammar,
      });
    } catch (err) {
      const message = err instanceof Error ? err.message : t(locale, 'dictionary_refresh_failed_body');
      window.alert(message);
    } finally {
      setIsRefreshing(false);
    }
  };

  return (
    <div className="fixed inset-0 z-[65] flex items-end justify-center bg-slate-950/55 p-3 backdrop-blur-md sm:p-4 md:items-center">
      <div className={cardClass}>
        <div className="mb-5 flex items-start justify-between gap-4">
          <div className="min-w-0">
            <p className={`text-sm ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>
              {learningLanguageLabel(currentEntry.language, locale)}
            </p>
            <h3 className={`mt-1 break-words text-3xl font-semibold tracking-tight sm:text-4xl ${isDarkMode ? 'text-slate-50' : 'text-stone-900'}`}>
              {displayWord(currentEntry)}
            </h3>
            <p className="mt-1 text-lg font-semibold text-orange-500">{currentEntry.translation}</p>
          </div>
          <button
            onClick={onClose}
            className={`rounded-2xl border p-2 ${isDarkMode ? 'border-white/10 text-slate-300 hover:bg-white/5' : 'border-stone-200 text-stone-700 hover:bg-stone-50'}`}
          >
            <XMarkIcon className="h-5 w-5" />
          </button>
        </div>

        <div className="mb-5 flex flex-wrap gap-2">
          {onRefreshDetails && (
            <button
              onClick={handleRefresh}
              disabled={isRefreshing}
              className={`${sectionClass} inline-flex items-center gap-2 px-4 py-2 text-sm font-medium ${isDarkMode ? 'text-slate-100' : 'text-stone-800'}`}
            >
              <ArrowPathIcon className={`h-4 w-4 ${isRefreshing ? 'animate-spin' : ''}`} />
              {t(locale, 'detail_refresh_action')}
            </button>
          )}
          {onEdit && (
            <button
              onClick={() => setIsEditing((value) => !value)}
              className={`${sectionClass} inline-flex items-center gap-2 px-4 py-2 text-sm font-medium ${isDarkMode ? 'text-slate-100' : 'text-stone-800'}`}
            >
              <PencilSquareIcon className="h-4 w-4" />
              {isEditing ? t(locale, 'detail_edit_cancel') : t(locale, 'detail_edit_action')}
            </button>
          )}
          <button
            onClick={() => {
              onDelete(currentEntry.id);
              onClose();
            }}
            className="rounded-[1.2rem] border border-red-300/40 px-4 py-2 text-sm font-medium text-red-400 transition-colors hover:bg-red-500/10"
          >
            {t(locale, 'modal_delete_knot')}
          </button>
        </div>

        {isEditing ? (
          <div className="space-y-4">
            <section className={sectionClass}>
              <div className="grid gap-3 sm:grid-cols-2">
                <div>
                  <label className={`mb-2 block text-xs font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                    {t(locale, 'add_word_label')}
                  </label>
                  <input value={draft.word} onChange={(event) => setDraft((prev) => ({ ...prev, word: event.target.value }))} className={inputClass} />
                </div>
                <div>
                  <label className={`mb-2 block text-xs font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                    {t(locale, 'add_meaning')}
                  </label>
                  <input value={draft.translation} onChange={(event) => setDraft((prev) => ({ ...prev, translation: event.target.value }))} className={inputClass} />
                </div>
              </div>
            </section>

            <section className={sectionClass}>
              <label className={`mb-2 block text-xs font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                {t(locale, 'add_sample_sentence')}
              </label>
              <textarea
                value={draft.sampleUsage || ''}
                onChange={(event) => setDraft((prev) => ({ ...prev, sampleUsage: event.target.value }))}
                className={`${inputClass} min-h-[110px]`}
              />
              <textarea
                value={draft.sampleUsageTranslation || ''}
                onChange={(event) => setDraft((prev) => ({ ...prev, sampleUsageTranslation: event.target.value }))}
                className={`${inputClass} mt-3 min-h-[90px]`}
                placeholder={t(locale, 'add_sample_translation_placeholder')}
              />
            </section>

            <section className={sectionClass}>
              <label className={`mb-2 block text-xs font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                {t(locale, 'add_memory_anchor')}
              </label>
              <textarea
                value={draft.context || ''}
                onChange={(event) => setDraft((prev) => ({ ...prev, context: event.target.value }))}
                className={`${inputClass} min-h-[110px]`}
              />
              <div className="mt-3 flex flex-wrap gap-2">
                {contextHints(locale).map((hint) => (
                  <button
                    key={hint}
                    type="button"
                    onClick={() => applyHint(hint)}
                    className={`rounded-full border px-3 py-1.5 text-xs ${
                      isDarkMode ? 'border-white/10 bg-white/5 text-slate-300' : 'border-stone-200 bg-white text-stone-700'
                    }`}
                  >
                    {hint}
                  </button>
                ))}
              </div>
            </section>

            <section className={sectionClass}>
              <label className={`mb-2 block text-xs font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                {t(locale, 'modal_tags')}
              </label>
              <div className="flex gap-2">
                <input
                  value={tagInput}
                  onChange={(event) => setTagInput(event.target.value)}
                  onKeyDown={(event) => {
                    if (event.key === 'Enter') {
                      event.preventDefault();
                      addTag();
                    }
                  }}
                  className={inputClass}
                  placeholder={t(locale, 'detail_add_tag_placeholder')}
                />
                <button onClick={addTag} className="rounded-[1rem] border border-orange-300 px-4 py-3 text-sm font-medium text-orange-500">
                  {t(locale, 'detail_add_tag_action')}
                </button>
              </div>
              <div className="mt-3 flex flex-wrap gap-2">
                {draft.tags.map((tag) => (
                  <button
                    key={tag}
                    onClick={() => setDraft((prev) => ({ ...prev, tags: prev.tags.filter((item) => item !== tag) }))}
                    className={`rounded-full px-3 py-1.5 text-xs ${isDarkMode ? 'bg-white/10 text-slate-300' : 'bg-stone-100 text-stone-700'}`}
                  >
                    {tag} ×
                  </button>
                ))}
              </div>
            </section>

            <div className="flex justify-end gap-2">
              <button
                onClick={() => setIsEditing(false)}
                className={`rounded-[1rem] border px-4 py-2.5 text-sm font-medium ${isDarkMode ? 'border-white/10 text-slate-300' : 'border-stone-200 text-stone-700'}`}
              >
                {t(locale, 'detail_edit_cancel')}
              </button>
              <button
                onClick={handleSave}
                className="rounded-[1rem] border border-orange-300 bg-gradient-to-r from-orange-500 to-amber-500 px-4 py-2.5 text-sm font-semibold text-white"
              >
                {t(locale, 'detail_edit_save')}
              </button>
            </div>
          </div>
        ) : (
          <div className="space-y-4">
            <div className="grid gap-3 sm:grid-cols-2">
              <section className={sectionClass}>
                <p className={`text-[11px] font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                  {t(locale, 'modal_captured')}
                </p>
                <p className={`mt-2 ${isDarkMode ? 'text-slate-100' : 'text-stone-900'}`}>{relativeTimeLabel(currentEntry.createdAt, locale)}</p>
              </section>
              <section className={sectionClass}>
                <p className={`text-[11px] font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                  {t(locale, 'modal_tags')}
                </p>
                <div className="mt-2 flex flex-wrap gap-2">
                  {currentEntry.tags.length > 0 ? (
                    currentEntry.tags.map((tag) => (
                      <span key={tag} className={`rounded-full px-2.5 py-1 text-xs ${isDarkMode ? 'bg-white/10 text-slate-300' : 'bg-stone-100 text-stone-700'}`}>
                        {tag}
                      </span>
                    ))
                  ) : (
                    <span className={isDarkMode ? 'text-slate-400' : 'text-stone-500'}>{t(locale, 'detail_no_tags')}</span>
                  )}
                </div>
              </section>
            </div>

            <section className={sectionClass}>
              <p className={`mb-2 text-[11px] font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                {t(locale, 'modal_usage')}
              </p>
              <p className={`leading-7 ${isDarkMode ? 'text-slate-100' : 'text-stone-900'}`}>{currentEntry.sampleUsage || t(locale, 'modal_no_sample')}</p>
              {currentEntry.sampleUsageTranslation && (
                <p className={`mt-3 leading-7 ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>{currentEntry.sampleUsageTranslation}</p>
              )}
            </section>

            <section className={sectionClass}>
              <p className={`mb-2 text-[11px] font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                {t(locale, 'modal_memory_anchor')}
              </p>
              <p className={`leading-7 ${isDarkMode ? 'text-slate-100' : 'text-stone-900'}`}>{currentEntry.context || t(locale, 'modal_no_anchor')}</p>
            </section>

            {detailGrammar.length > 0 && (
              <section className={sectionClass}>
                <p className={`mb-3 text-[11px] font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                  {t(locale, 'detail_grammar')}
                </p>
                <div className="grid gap-2 sm:grid-cols-2">
                  {detailGrammar.map((item) => (
                    <div key={`${item.label}-${item.value}`} className={`rounded-[1rem] border px-3 py-2 ${isDarkMode ? 'border-white/10 bg-white/5' : 'border-stone-200 bg-white'}`}>
                      <p className={`text-xs ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>{item.label}</p>
                      <p className={`mt-1 font-medium ${isDarkMode ? 'text-slate-100' : 'text-stone-900'}`}>{item.value}</p>
                    </div>
                  ))}
                </div>
              </section>
            )}

            {currentEntry.aiExpansion && (
              <section className={sectionClass}>
                <p className={`mb-2 text-[11px] font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                  {t(locale, 'modal_ai_context')}
                </p>
                <p className={`leading-7 ${isDarkMode ? 'text-slate-100' : 'text-stone-900'}`}>{currentEntry.aiExpansion.exampleSentence}</p>
                {currentEntry.aiExpansion.etymology && (
                  <p className={`mt-3 text-sm leading-7 ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>
                    {t(locale, 'modal_etymology', { value: currentEntry.aiExpansion.etymology })}
                  </p>
                )}
                {currentEntry.aiExpansion.synonyms.length > 0 && (
                  <div className="mt-3 flex flex-wrap gap-2">
                    {currentEntry.aiExpansion.synonyms.map((synonym) => (
                      <span key={synonym} className={`rounded-full px-2.5 py-1 text-xs ${isDarkMode ? 'bg-white/10 text-slate-300' : 'bg-stone-100 text-stone-700'}`}>
                        {synonym}
                      </span>
                    ))}
                  </div>
                )}
              </section>
            )}

            {effectiveGrammar?.partOfSpeech && (
              <div className={`inline-flex w-fit items-center rounded-full px-3 py-1.5 text-xs font-semibold ${isDarkMode ? 'bg-orange-400/15 text-orange-200' : 'bg-orange-100 text-orange-700'}`}>
                {wordPartOfSpeechLabel(effectiveGrammar.partOfSpeech, locale)}
              </div>
            )}
          </div>
        )}
      </div>
    </div>
  );
};
