import React, { useState } from 'react';
import { BoltIcon, ChevronLeftIcon } from '@heroicons/react/24/outline';
import { useNavigate } from 'react-router-dom';
import { Locale, t } from '../i18n';
import { autoFillWord, isQuotaExceededError } from '../services/aiService';
import { learningLanguageLabel, proficiencyLabel } from '../lib/uiHelpers';
import { AppProficiencyLevel, WordEntry } from '../types';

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
  const [word, setWord] = useState('');
  const [translation, setTranslation] = useState('');
  const [sampleUsage, setSampleUsage] = useState('');
  const [sampleUsageTranslation, setSampleUsageTranslation] = useState('');
  const [context, setContext] = useState('');
  const [partOfSpeech, setPartOfSpeech] = useState('');
  const [article, setArticle] = useState('');
  const [pluralForm, setPluralForm] = useState('');
  const [presentForm, setPresentForm] = useState('');
  const [pastForm, setPastForm] = useState('');
  const [pastParticiple, setPastParticiple] = useState('');
  const [isAutoFilling, setIsAutoFilling] = useState(false);
  const [showGrammarDetails, setShowGrammarDetails] = useState(false);
  const navigate = useNavigate();

  const cardClass = isDarkMode
    ? 'rounded-[1.8rem] border border-white/10 bg-white/5 p-6'
    : 'rounded-[1.8rem] border border-white/80 bg-white/75 p-6 shadow-[0_24px_60px_-34px_rgba(15,23,42,0.3)]';

  const inputClass = isDarkMode
    ? 'w-full rounded-2xl border border-white/10 bg-slate-950/60 px-4 py-3 text-slate-100 placeholder:text-slate-500 outline-none transition-colors focus:border-orange-400'
    : 'w-full rounded-2xl border border-slate-200 bg-white/90 px-4 py-3 text-slate-900 placeholder:text-slate-400 outline-none transition-colors focus:border-orange-400';

  const contextHints =
    locale === 'zh-CN'
      ? ['在地铁通勤时', '在咖啡店排队时', '在工作会议中', '在 YouTube 视频里', '在播客里', '和朋友聊天时']
      : locale === 'zh-TW'
        ? ['在捷運通勤時', '在咖啡店排隊時', '在工作會議中', '在 YouTube 影片裡', '在 Podcast 裡', '和朋友聊天時']
        : ['On the train commute', 'In a cafe queue', 'During a work meeting', 'From a YouTube video', 'From a podcast episode', 'While texting a friend'];

  const canUseAutofill = !aiQuotaExceeded && remainingDailyAutoFills > 0;

  const handleAutoFill = async () => {
    if (!word || !canUseAutofill) return;
    setIsAutoFilling(true);

    try {
      const result = await autoFillWord(word, targetLanguage, proficiencyLevel);
      setTranslation(result.translation);
      setSampleUsage(result.sampleUsage);
      setSampleUsageTranslation(result.sampleUsageTranslation);
      setArticle(result.grammar?.article || '');
      setPluralForm(result.grammar?.pluralForm || '');
      setPresentForm(result.grammar?.presentForm || '');
      setPastForm(result.grammar?.pastForm || '');
      setPastParticiple(result.grammar?.pastParticiple || '');
      setPartOfSpeech(result.grammar?.partOfSpeech || '');
      setShowGrammarDetails(Boolean(result.grammar));
      onConsumeAutoFillCredit();
    } catch (err) {
      if (isQuotaExceededError(err)) onQuotaExceeded();
      const message = err instanceof Error ? err.message : 'Unknown error';
      alert(t(locale, 'add_autofill_failed', { message }));
    } finally {
      setIsAutoFilling(false);
    }
  };

  const applyHint = (hint: string) => {
    setContext((prev) => {
      if (!prev.trim()) return hint;
      if (prev.includes(hint)) return prev;
      return `${prev} · ${hint}`;
    });
  };

  const handleSubmit = (event: React.FormEvent) => {
    event.preventDefault();
    if (!word || (!translation && !isAutoFilling)) return;

    onAdd({
      word,
      translation: translation || '...',
      sampleUsage,
      sampleUsageTranslation,
      context,
      language: targetLanguage,
      tags: [],
      grammar: showGrammarDetails
        ? {
            partOfSpeech: partOfSpeech ? (partOfSpeech as WordEntry['grammar']['partOfSpeech']) : undefined,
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
    <div className="mx-auto max-w-3xl px-6 pb-32 pt-10 md:px-8">
      <div className="mb-8 flex items-center gap-4">
        <button
          onClick={() => navigate(-1)}
          className={`rounded-full border p-2 ${isDarkMode ? 'border-white/10 text-slate-300 hover:bg-white/5' : 'border-transparent text-slate-600 hover:border-white/70 hover:bg-white/70'}`}
        >
          <ChevronLeftIcon className="h-6 w-6" />
        </button>
        <div>
          <h1 className={`text-4xl font-bold tracking-tight ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{t(locale, 'add_title')}</h1>
          <p className={`mt-2 text-sm leading-7 ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>
            {learningLanguageLabel(targetLanguage, locale)} · {proficiencyLabel(proficiencyLevel)}
          </p>
        </div>
      </div>

      <form onSubmit={handleSubmit} className="space-y-6">
        <section className={cardClass}>
          <label className={`mb-3 block text-xs font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>
            {t(locale, 'add_word_label')}
          </label>
          <div className="relative">
            <input
              autoFocus
              className={`${inputClass} pr-16 text-xl font-semibold md:text-2xl`}
              placeholder={t(locale, 'add_word_hint', { language: learningLanguageLabel(targetLanguage, locale) })}
              value={word}
              onChange={(event) => setWord(event.target.value)}
            />
            {word && (
              <button
                type="button"
                onClick={handleAutoFill}
                disabled={!canUseAutofill || isAutoFilling}
                className={`absolute right-2.5 top-1/2 flex h-11 w-11 -translate-y-1/2 items-center justify-center rounded-xl border transition-all ${
                  !canUseAutofill || isAutoFilling
                    ? 'cursor-not-allowed border-slate-400 bg-slate-500/60 text-white opacity-60'
                    : 'border-orange-300 bg-orange-500 text-white hover:scale-105 hover:bg-orange-600'
                }`}
              >
                <BoltIcon className="h-5 w-5" />
              </button>
            )}
          </div>
          <p className={`mt-3 text-sm leading-7 ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{t(locale, 'add_autofill_info')}</p>
          <p className={`mt-2 text-sm font-medium ${canUseAutofill ? (isDarkMode ? 'text-orange-300' : 'text-orange-700') : 'text-red-400'}`}>
            {t(locale, 'ai_autofill_remaining', { count: remainingDailyAutoFills })}
          </p>
        </section>

        <section className={cardClass}>
          <div className="grid gap-5">
            <div>
              <label className={`mb-3 block text-xs font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{t(locale, 'add_meaning')}</label>
              <input
                className={inputClass}
                placeholder={t(locale, 'add_meaning_placeholder')}
                value={translation}
                onChange={(event) => setTranslation(event.target.value)}
              />
            </div>

            <div>
              <label className={`mb-3 block text-xs font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{t(locale, 'add_sample_sentence')}</label>
              <div className="space-y-3">
                <textarea
                  className={`${inputClass} min-h-[92px] leading-7`}
                  placeholder={t(locale, 'add_sample_sentence_placeholder')}
                  value={sampleUsage}
                  onChange={(event) => setSampleUsage(event.target.value)}
                />
                <textarea
                  className={`${inputClass} min-h-[80px] leading-7`}
                  placeholder={t(locale, 'add_sample_translation_placeholder')}
                  value={sampleUsageTranslation}
                  onChange={(event) => setSampleUsageTranslation(event.target.value)}
                />
              </div>
            </div>
          </div>
        </section>

        <section className={cardClass}>
          <div className="mb-3 flex items-center justify-between">
            <label className={`text-xs font-semibold uppercase tracking-[0.22em] ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{t(locale, 'add_memory_anchor')}</label>
            <button
              type="button"
              onClick={() => setShowGrammarDetails((value) => !value)}
              className={`rounded-full border px-3 py-1.5 text-xs ${showGrammarDetails ? 'border-orange-300 bg-orange-500/10 text-orange-500' : isDarkMode ? 'border-white/10 text-slate-300' : 'border-slate-200 text-slate-700'}`}
            >
              {t(locale, 'add_grammar_toggle')}
            </button>
          </div>
          <textarea
            className={`${inputClass} min-h-[96px] leading-7`}
            placeholder={t(locale, 'add_memory_anchor_placeholder')}
            value={context}
            onChange={(event) => setContext(event.target.value)}
          />
          <div className="mt-3 flex flex-wrap gap-2">
            {contextHints.map((hint) => (
              <button
                key={hint}
                type="button"
                onClick={() => applyHint(hint)}
                className={`rounded-full border px-3 py-1.5 text-xs transition-colors ${isDarkMode ? 'border-white/10 bg-white/5 text-slate-300 hover:bg-white/10' : 'border-white/80 bg-white/75 text-slate-600 hover:bg-white'}`}
              >
                {hint}
              </button>
            ))}
          </div>
          <p className={`mt-2 text-xs ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{t(locale, 'add_memory_anchor_quickpick')}</p>

          {showGrammarDetails && (
            <div className="mt-5 grid gap-3 md:grid-cols-2">
              <input className={inputClass} placeholder="Part of speech" value={partOfSpeech} onChange={(event) => setPartOfSpeech(event.target.value)} />
              <input className={inputClass} placeholder="Article" value={article} onChange={(event) => setArticle(event.target.value)} />
              <input className={inputClass} placeholder="Plural form" value={pluralForm} onChange={(event) => setPluralForm(event.target.value)} />
              <input className={inputClass} placeholder="Present form" value={presentForm} onChange={(event) => setPresentForm(event.target.value)} />
              <input className={inputClass} placeholder="Past form" value={pastForm} onChange={(event) => setPastForm(event.target.value)} />
              <input className={inputClass} placeholder="Past participle" value={pastParticiple} onChange={(event) => setPastParticiple(event.target.value)} />
            </div>
          )}
        </section>

        <button
          type="submit"
          disabled={!word || (!translation && !isAutoFilling)}
          className="w-full rounded-[1.5rem] border border-orange-300 bg-gradient-to-r from-orange-500 to-amber-500 px-6 py-4 text-lg font-semibold text-white transition-all hover:scale-[1.01] disabled:cursor-not-allowed disabled:border-slate-400 disabled:bg-slate-400"
        >
          {t(locale, 'add_capture')}
        </button>
      </form>
    </div>
  );
};
