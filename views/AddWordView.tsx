import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { ChevronLeftIcon, BoltIcon } from '@heroicons/react/24/outline';
import { WordEntry } from '../types';
import { Locale, t } from '../i18n';
import { autoFillWord, isQuotaExceededError } from '../services/geminiService';
import { InfoHint } from '../components/common/InfoHint';
import { learningLanguageLabel } from '../lib/uiHelpers';

const glassCard = 'bg-white/55 backdrop-blur-xl border border-white/65 rounded-3xl shadow-sm';

export const AddWordView: React.FC<{
  onAdd: (entry: Omit<WordEntry, 'id' | 'createdAt'>) => void;
  aiQuotaExceeded: boolean;
  onQuotaExceeded: () => void;
  targetLanguage: string;
  locale: Locale;
}> = ({ onAdd, aiQuotaExceeded, onQuotaExceeded, targetLanguage, locale }) => {
  const [word, setWord] = useState('');
  const [translation, setTranslation] = useState('');
  const [sampleUsage, setSampleUsage] = useState('');
  const [sampleUsageTranslation, setSampleUsageTranslation] = useState('');
  const [context, setContext] = useState('');
  const [isAutoFilling, setIsAutoFilling] = useState(false);
  const navigate = useNavigate();

  const contextHints =
    locale === 'zh-CN'
      ? ['在地铁通勤时', '在咖啡店排队时', '在工作会议中', '在 YouTube 视频里', '在播客里', '和朋友聊天时']
      : locale === 'zh-TW'
      ? ['在捷運通勤時', '在咖啡店排隊時', '在工作會議中', '在 YouTube 影片裡', '在 Podcast 裡', '和朋友聊天時']
      : [
          'On the train commute',
          'In a cafe queue',
          'During a work meeting',
          'From a YouTube video',
          'From a podcast episode',
          'While texting a friend',
        ];

  const handleAutoFill = async () => {
    if (!word || aiQuotaExceeded) return;
    setIsAutoFilling(true);
    try {
      const result = await autoFillWord(word, targetLanguage);
      setTranslation(result.translation);
      setSampleUsage(result.sampleUsage);
      setSampleUsageTranslation(result.sampleUsageTranslation);
    } catch (err) {
      if (isQuotaExceededError(err)) onQuotaExceeded();
      const message = err instanceof Error ? err.message : 'Unknown error';
      alert(t(locale, 'add_autofill_failed', { message }));
    } finally {
      setIsAutoFilling(false);
    }
  };

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!word || (!translation && !isAutoFilling)) return;
    onAdd({
      word,
      translation: translation || '...',
      sampleUsage,
      sampleUsageTranslation,
      context,
      language: targetLanguage,
      tags: [],
    });
    navigate('/');
  };

  const applyHint = (hint: string) => {
    setContext((prev) => {
      if (!prev.trim()) return hint;
      if (prev.includes(hint)) return prev;
      return `${prev} · ${hint}`;
    });
  };

  return (
    <div className="px-6 md:px-8 pt-10 pb-32 max-w-3xl mx-auto">
      <div className="flex items-center gap-4 mb-9">
        <button onClick={() => navigate(-1)} className="p-2 -ml-2 text-gray-600 hover:bg-white/70 border border-transparent hover:border-white/70 rounded-full transition-colors">
          <ChevronLeftIcon className="w-6 h-6" />
        </button>
        <h1 className="text-4xl font-bold text-gray-900 serif tracking-tight">{t(locale, 'add_title')}</h1>
      </div>

      <form onSubmit={handleSubmit} className="space-y-7">
        <div className={`${glassCard} p-6`}>
          <label className="flex items-center gap-2 text-xs font-semibold text-gray-500 uppercase tracking-widest mb-3">
            {t(locale, 'add_word_label')}
            <InfoHint label={t(locale, 'add_word_label')} text={t(locale, 'hint_word')} />
          </label>
          <div className="relative">
            <input
              data-tour="add-word-input"
              autoFocus
              className="w-full bg-white/80 border border-white/80 rounded-2xl px-5 py-4 text-xl md:text-2xl font-semibold text-gray-900 placeholder:text-sm md:placeholder:text-base placeholder:font-medium placeholder:text-gray-500 focus:border-orange-400 outline-none transition-colors pr-16"
              placeholder={t(locale, 'add_word_hint', { language: learningLanguageLabel(targetLanguage, locale) })}
              value={word}
              onChange={(e) => setWord(e.target.value)}
            />
            {word && (
              <button
                data-tour="add-ai-fill"
                type="button"
                onClick={handleAutoFill}
                disabled={isAutoFilling || aiQuotaExceeded}
                title={aiQuotaExceeded ? t(locale, 'settings_cost_quota') : 'Auto-fill with AI'}
                className={`absolute right-2.5 top-1/2 -translate-y-1/2 w-11 h-11 flex items-center justify-center rounded-xl text-white border transition-all ${
                  isAutoFilling || aiQuotaExceeded
                    ? 'bg-gray-400 border-gray-400 opacity-60 cursor-not-allowed'
                    : 'bg-orange-500 border-orange-400 hover:bg-orange-600 hover:scale-105 active:scale-95'
                }`}
              >
                <BoltIcon className="w-5 h-5" />
              </button>
            )}
          </div>
          <p className="mt-3 text-sm text-gray-500 leading-7">{t(locale, 'add_autofill_info')}</p>
          {aiQuotaExceeded && <p className="mt-1 text-sm font-semibold text-orange-700">{t(locale, 'add_quota_paused')}</p>}
        </div>

        <div className={`${glassCard} p-6 space-y-6`}>
          <div>
            <label className="block text-xs font-semibold text-gray-500 uppercase tracking-widest mb-3">{t(locale, 'add_meaning')}</label>
            <input
              className="w-full bg-white/80 border border-white/80 rounded-2xl px-5 py-4 text-xl font-medium text-gray-900 focus:border-orange-400 outline-none transition-colors"
              placeholder={t(locale, 'add_meaning_placeholder')}
              value={translation}
              onChange={(e) => setTranslation(e.target.value)}
            />
          </div>

          <div>
            <label className="block text-xs font-semibold text-gray-500 uppercase tracking-widest mb-3">{t(locale, 'add_sample_sentence')}</label>
            <div className="space-y-3">
              <textarea
                className="w-full bg-white/80 border border-white/80 rounded-2xl px-5 py-4 text-lg font-medium text-gray-800 leading-8 focus:border-orange-400 outline-none transition-colors min-h-[90px]"
                placeholder={t(locale, 'add_sample_sentence_placeholder')}
                value={sampleUsage}
                onChange={(e) => setSampleUsage(e.target.value)}
              />
              <textarea
                className="w-full bg-white/70 border border-white/70 rounded-2xl px-5 py-4 text-base font-medium text-gray-600 leading-7 focus:bg-white focus:border-orange-300 outline-none transition-colors min-h-[75px]"
                placeholder={t(locale, 'add_sample_translation_placeholder')}
                value={sampleUsageTranslation}
                onChange={(e) => setSampleUsageTranslation(e.target.value)}
              />
            </div>
          </div>
        </div>

        <div className={`${glassCard} p-6`}>
          <label className="flex items-center gap-2 text-xs font-semibold text-gray-500 uppercase tracking-widest mb-3">
            {t(locale, 'add_memory_anchor')}
            <InfoHint label={t(locale, 'add_memory_anchor')} text={t(locale, 'hint_memory_anchor')} />
          </label>
          <textarea
            className="w-full bg-white/80 border border-white/80 rounded-2xl px-5 py-4 text-base text-gray-800 leading-7 focus:border-orange-400 outline-none transition-colors min-h-[95px]"
            placeholder={t(locale, 'add_memory_anchor_placeholder')}
            value={context}
            onChange={(e) => setContext(e.target.value)}
          />
          <div className="mt-3 flex flex-wrap gap-2">
            {contextHints.map((hint) => (
              <button
                key={hint}
                type="button"
                onClick={() => applyHint(hint)}
                className="px-3 py-1.5 rounded-full border border-white/80 bg-white/70 text-xs text-gray-600 hover:bg-white transition-colors"
              >
                {hint}
              </button>
            ))}
          </div>
          <p className="text-xs text-gray-500 mt-2">{t(locale, 'add_memory_anchor_quickpick')}</p>
        </div>

        <button
          type="submit"
          disabled={!word || (!translation && !isAutoFilling)}
          className="w-full bg-orange-500 hover:bg-orange-600 text-white py-5 rounded-2xl font-semibold text-lg shadow-sm border border-orange-400 transition-all duration-200 hover:shadow disabled:bg-gray-300 disabled:border-gray-300 disabled:text-gray-500 disabled:cursor-not-allowed"
        >
          {t(locale, 'add_capture')}
        </button>
      </form>
    </div>
  );
};
