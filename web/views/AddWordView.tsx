import React, { useState } from 'react';
import { BoltIcon, ChevronLeftIcon, PlusIcon } from '@heroicons/react/24/outline';
import { useNavigate } from 'react-router-dom';
import { Locale, t } from '../i18n';
import { autoFillWord, isQuotaExceededError } from '../services/aiService';
import { contextHints, learnerTranslationLanguageLabel, learningLanguageLabel, proficiencyLabel } from '../lib/uiHelpers';
import { AppProficiencyLevel, WordEntry, WordPartOfSpeech } from '../types';

export const AddWordView: React.FC<{
  onAdd: (entry: Omit<WordEntry, 'id' | 'createdAt' | 'aiExpansion'>) => void;
  aiQuotaExceeded: boolean;
  remainingDailyAutoFills: number;
  onConsumeAutoFillCredit: () => void;
  onQuotaExceeded: () => void;
  targetLanguage: string;
  proficiencyLevel: AppProficiencyLevel;
  locale: Locale;
  isDarkMode: boolean;
}> = ({
  onAdd,
  aiQuotaExceeded,
  remainingDailyAutoFills,
  onConsumeAutoFillCredit,
  onQuotaExceeded,
  targetLanguage,
  proficiencyLevel,
  locale,
  isDarkMode,
}) => {
  const navigate = useNavigate();
  const [word, setWord] = useState('');
  const [translation, setTranslation] = useState('');
  const [sampleUsage, setSampleUsage] = useState('');
  const [sampleUsageTranslation, setSampleUsageTranslation] = useState('');
  const [context, setContext] = useState('');
  const [showDetails, setShowDetails] = useState(false);
  const [tagInput, setTagInput] = useState('');
  const [tags, setTags] = useState<string[]>([]);
  const [partOfSpeech, setPartOfSpeech] = useState<WordPartOfSpeech | ''>('');
  const [article, setArticle] = useState('');
  const [pluralForm, setPluralForm] = useState('');
  const [presentForm, setPresentForm] = useState('');
  const [pastForm, setPastForm] = useState('');
  const [pastParticiple, setPastParticiple] = useState('');
  const [isAutoFilling, setIsAutoFilling] = useState(false);

  const cardClass = isDarkMode
    ? 'rounded-[1.8rem] border border-white/10 bg-white/5 p-5 shadow-[0_24px_60px_-36px_rgba(0,0,0,0.45)] sm:p-6'
    : 'rounded-[1.8rem] border border-white/80 bg-white/74 p-5 shadow-[0_24px_60px_-34px_rgba(15,23,42,0.16)] sm:p-6';
  const inputClass = isDarkMode
    ? 'w-full rounded-[1.1rem] border border-white/10 bg-slate-950/55 px-4 py-3 text-slate-100 outline-none placeholder:text-slate-500'
    : 'w-full rounded-[1.1rem] border border-stone-200 bg-white px-4 py-3 text-stone-900 outline-none placeholder:text-stone-400';
  const contextHintItems = contextHints(locale);
  const canUseAutofill = !aiQuotaExceeded && remainingDailyAutoFills > 0;

  const handleAutoFill = async () => {
    if (!word.trim() || !canUseAutofill) return;
    setIsAutoFilling(true);
    try {
      const result = await autoFillWord(word, targetLanguage, proficiencyLevel);
      setTranslation(result.translation);
      setSampleUsage(result.sampleUsage);
      setSampleUsageTranslation(result.sampleUsageTranslation);
      setPartOfSpeech((result.grammar?.partOfSpeech as WordPartOfSpeech | undefined) ?? '');
      setArticle(result.grammar?.article || '');
      setPluralForm(result.grammar?.pluralForm || '');
      setPresentForm(result.grammar?.presentForm || '');
      setPastForm(result.grammar?.pastForm || '');
      setPastParticiple(result.grammar?.pastParticiple || '');
      setShowDetails(Boolean(result.grammar));
      onConsumeAutoFillCredit();
    } catch (err) {
      if (isQuotaExceededError(err)) onQuotaExceeded();
      const message = err instanceof Error ? err.message : 'Unknown error';
      window.alert(t(locale, 'add_autofill_failed', { message }));
    } finally {
      setIsAutoFilling(false);
    }
  };

  const applyHint = (hint: string) => {
    setContext((prev) => {
      const current = prev.trim();
      if (!current) return hint;
      if (current.includes(hint)) return prev;
      return `${current} · ${hint}`;
    });
  };

  const addTag = () => {
    const nextTag = tagInput.trim();
    if (!nextTag) return;
    setTags((prev) => Array.from(new Set([...prev, nextTag])));
    setTagInput('');
  };

  const handleSubmit = (event: React.FormEvent) => {
    event.preventDefault();
    if (!word.trim() || !translation.trim()) return;

    onAdd({
      word: word.trim(),
      translation: translation.trim(),
      sampleUsage,
      sampleUsageTranslation,
      context,
      language: targetLanguage,
      tags,
      grammar: showDetails
        ? {
            partOfSpeech: partOfSpeech || undefined,
            article,
            headlineInfo: '',
            briefHint: '',
            pluralForm,
            diminutiveForm: '',
            presentForm,
            pastForm,
            pastParticiple,
            comparativeForm: '',
            superlativeForm: '',
            paradigm: [],
            notes: [],
          }
        : undefined,
    });
    navigate('/');
  };

  return (
    <div className="mx-auto w-full max-w-4xl px-4 pb-32 pt-6 sm:px-6 lg:px-8">
      <div className="mb-6 flex items-center gap-4">
        <button
          onClick={() => navigate(-1)}
          className={`rounded-full border p-2 ${isDarkMode ? 'border-white/10 text-slate-300 hover:bg-white/5' : 'border-stone-200 text-stone-700 hover:bg-white'}`}
        >
          <ChevronLeftIcon className="h-6 w-6" />
        </button>
        <div>
          <h1 className={`text-4xl font-semibold tracking-tight ${isDarkMode ? 'text-slate-50' : 'text-stone-900'}`}>{t(locale, 'add_title')}</h1>
          <p className={`mt-2 text-sm leading-7 ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>
            {learningLanguageLabel(targetLanguage, locale)} · {proficiencyLabel(proficiencyLevel)}
          </p>
        </div>
      </div>

      <form onSubmit={handleSubmit} className="space-y-5">
        <section className={cardClass}>
          <label className={`mb-3 block text-xs font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
            {t(locale, 'add_word_label')}
          </label>
          <div className="relative">
            <input
              autoFocus
              className={`${inputClass} pr-16 text-xl font-semibold text-orange-500 sm:text-2xl`}
              placeholder={t(locale, 'add_word_hint', { language: learningLanguageLabel(targetLanguage, locale) })}
              value={word}
              onChange={(event) => setWord(event.target.value)}
            />
            {word && (
              <button
                type="button"
                onClick={handleAutoFill}
                disabled={!canUseAutofill || isAutoFilling}
                className={`absolute right-2 top-1/2 flex h-11 w-11 -translate-y-1/2 items-center justify-center rounded-[0.95rem] border transition-colors ${
                  !canUseAutofill || isAutoFilling
                    ? 'cursor-not-allowed border-stone-400/20 bg-stone-400/20 text-stone-300'
                    : 'border-orange-300 bg-orange-500 text-white'
                }`}
              >
                <BoltIcon className="h-5 w-5" />
              </button>
            )}
          </div>
          <p className={`mt-3 text-sm leading-7 ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>{t(locale, 'add_autofill_info')}</p>
          <p className={`mt-2 text-sm font-medium ${canUseAutofill ? (isDarkMode ? 'text-orange-300' : 'text-orange-700') : 'text-red-400'}`}>
            {t(locale, 'ai_autofill_remaining', { count: remainingDailyAutoFills })}
          </p>
        </section>

        <section className={cardClass}>
          <div className="grid gap-5">
            <div>
              <label className={`mb-3 block text-xs font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                {t(locale, 'add_meaning', { language: learnerTranslationLanguageLabel(locale) })}
              </label>
              <input
                className={inputClass}
                placeholder={t(locale, 'add_meaning_placeholder')}
                value={translation}
                onChange={(event) => setTranslation(event.target.value)}
              />
            </div>

            <div>
              <label className={`mb-3 block text-xs font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                {t(locale, 'add_sample_sentence')}
              </label>
              <div className="space-y-3">
                <textarea
                  className={`${inputClass} min-h-[96px] leading-7`}
                  placeholder={t(locale, 'add_sample_sentence_placeholder')}
                  value={sampleUsage}
                  onChange={(event) => setSampleUsage(event.target.value)}
                />
                <textarea
                  className={`${inputClass} min-h-[82px] leading-7`}
                  placeholder={t(locale, 'add_sample_translation_placeholder')}
                  value={sampleUsageTranslation}
                  onChange={(event) => setSampleUsageTranslation(event.target.value)}
                />
              </div>
            </div>
          </div>
        </section>

        <section className={cardClass}>
          <div className="mb-3 flex items-center justify-between gap-3">
            <label className={`text-xs font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
              {t(locale, 'add_memory_anchor')}
            </label>
            <button
              type="button"
              onClick={() => setShowDetails((value) => !value)}
              className={`rounded-full border px-3 py-1.5 text-xs ${
                showDetails
                  ? 'border-orange-300 bg-orange-500/10 text-orange-500'
                  : isDarkMode
                    ? 'border-white/10 text-slate-300'
                    : 'border-stone-200 text-stone-700'
              }`}
            >
              {t(locale, 'add_grammar_toggle')}
            </button>
          </div>
          <textarea
            className={`${inputClass} min-h-[110px] leading-7`}
            placeholder={t(locale, 'add_memory_anchor_placeholder')}
            value={context}
            onChange={(event) => setContext(event.target.value)}
          />
          <div className="mt-3 flex flex-wrap gap-2">
            {contextHintItems.map((hint) => (
              <button
                key={hint}
                type="button"
                onClick={() => applyHint(hint)}
                className={`rounded-full border px-3 py-1.5 text-xs ${isDarkMode ? 'border-white/10 bg-white/5 text-slate-300' : 'border-stone-200 bg-white text-stone-700'}`}
              >
                {hint}
              </button>
            ))}
          </div>
        </section>

        {showDetails && (
          <section className={cardClass}>
            <h2 className={`mb-4 text-lg font-semibold ${isDarkMode ? 'text-slate-100' : 'text-stone-900'}`}>{t(locale, 'add_grammar_toggle')}</h2>
            <div className="grid gap-3 sm:grid-cols-2">
              <label>
                <span className={`mb-2 block text-sm ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>{t(locale, 'detail_part_of_speech')}</span>
                <select value={partOfSpeech} onChange={(event) => setPartOfSpeech(event.target.value as WordPartOfSpeech | '')} className={inputClass}>
                  <option value="">{t(locale, 'detail_part_of_speech_placeholder')}</option>
                  {['noun', 'verb', 'adjective', 'adverb', 'phrase', 'other'].map((item) => (
                    <option key={item} value={item}>
                      {item}
                    </option>
                  ))}
                </select>
              </label>
              <label>
                <span className={`mb-2 block text-sm ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>{t(locale, 'detail_article')}</span>
                <input value={article} onChange={(event) => setArticle(event.target.value)} className={inputClass} />
              </label>
              <label>
                <span className={`mb-2 block text-sm ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>{t(locale, 'detail_plural')}</span>
                <input value={pluralForm} onChange={(event) => setPluralForm(event.target.value)} className={inputClass} />
              </label>
              <label>
                <span className={`mb-2 block text-sm ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>{t(locale, 'detail_present')}</span>
                <input value={presentForm} onChange={(event) => setPresentForm(event.target.value)} className={inputClass} />
              </label>
              <label>
                <span className={`mb-2 block text-sm ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>{t(locale, 'detail_past')}</span>
                <input value={pastForm} onChange={(event) => setPastForm(event.target.value)} className={inputClass} />
              </label>
              <label>
                <span className={`mb-2 block text-sm ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>{t(locale, 'detail_past_participle')}</span>
                <input value={pastParticiple} onChange={(event) => setPastParticiple(event.target.value)} className={inputClass} />
              </label>
            </div>
          </section>
        )}

        <section className={cardClass}>
          <h2 className={`mb-4 text-lg font-semibold ${isDarkMode ? 'text-slate-100' : 'text-stone-900'}`}>{t(locale, 'modal_tags')}</h2>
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
            <button type="button" onClick={addTag} className="rounded-[1rem] border border-orange-300 px-4 py-3 text-sm font-medium text-orange-500">
              <PlusIcon className="h-4 w-4" />
            </button>
          </div>
          <div className="mt-3 flex flex-wrap gap-2">
            {tags.map((tag) => (
              <button key={tag} type="button" onClick={() => setTags((prev) => prev.filter((item) => item !== tag))} className={`rounded-full px-3 py-1.5 text-xs ${isDarkMode ? 'bg-white/10 text-slate-300' : 'bg-stone-100 text-stone-700'}`}>
                {tag} ×
              </button>
            ))}
          </div>
        </section>

        <button
          type="submit"
          disabled={!word.trim() || !translation.trim()}
          className="w-full rounded-[1.4rem] border border-orange-300 bg-gradient-to-r from-orange-500 to-amber-500 px-6 py-4 text-lg font-semibold text-white disabled:cursor-not-allowed disabled:border-stone-400 disabled:bg-stone-400"
        >
          {t(locale, 'add_capture')}
        </button>
      </form>
    </div>
  );
};
