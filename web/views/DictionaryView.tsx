import React, { useMemo, useState } from 'react';
import { ArrowPathIcon, DocumentTextIcon, MagnifyingGlassIcon, PlusIcon, SparklesIcon } from '@heroicons/react/24/outline';
import { useNavigate } from 'react-router-dom';
import { Locale, t } from '../i18n';
import { dictionaryAlphabet, dictionarySectionTitle, dictionarySortKey, displayWord, learningLanguageLabel, matchesFirstLetterQuery, normalizedFirstLetterQuery } from '../lib/uiHelpers';
import { WordEntry } from '../types';
import { KnotDetailModal } from '../components/words/KnotDetailModal';

type WordDraft = Omit<WordEntry, 'id' | 'createdAt' | 'aiExpansion'>;

export const DictionaryView: React.FC<{
  vocab: WordEntry[];
  locale: Locale;
  preferredLanguage: string;
  onDelete: (id: string) => void;
  onEdit: (id: string, draft: WordDraft) => void;
  onNormalizeWords: () => void;
  onRefreshWordBook: () => Promise<number>;
  onRefreshDetails: (id: string) => Promise<WordEntry>;
  isDarkMode: boolean;
}> = ({ vocab, locale, preferredLanguage, onDelete, onEdit, onNormalizeWords, onRefreshWordBook, onRefreshDetails, isDarkMode }) => {
  const navigate = useNavigate();
  const [searchText, setSearchText] = useState('');
  const [selectedLanguage, setSelectedLanguage] = useState(preferredLanguage);
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [isRefreshingBook, setIsRefreshingBook] = useState(false);

  const shellClass = isDarkMode
    ? 'rounded-[1.8rem] border border-white/10 bg-white/5 shadow-[0_24px_60px_-36px_rgba(0,0,0,0.5)]'
    : 'rounded-[1.8rem] border border-white/80 bg-white/72 shadow-[0_24px_60px_-34px_rgba(15,23,42,0.18)]';
  const cardClass = isDarkMode
    ? 'rounded-[1.35rem] border border-white/10 bg-white/5'
    : 'rounded-[1.35rem] border border-stone-200/80 bg-white/80';
  const rowClass = isDarkMode
    ? 'rounded-[1.2rem] border border-white/10 bg-white/5 hover:bg-white/10'
    : 'rounded-[1.2rem] border border-stone-200/80 bg-white/80 hover:bg-white';

  const languageOptions = useMemo(
    () =>
      Array.from(new Set(vocab.map((entry) => entry.language))).sort((lhs, rhs) =>
        learningLanguageLabel(lhs, locale).localeCompare(learningLanguageLabel(rhs, locale))
      ),
    [locale, vocab]
  );

  const activeLanguage = languageOptions.includes(selectedLanguage) ? selectedLanguage : languageOptions[0] ?? '';
  const normalizedQuery = normalizedFirstLetterQuery(searchText);

  const filteredEntries = useMemo(
    () =>
      vocab
        .filter((entry) => (!activeLanguage ? true : entry.language === activeLanguage))
        .filter((entry) =>
          matchesFirstLetterQuery(normalizedQuery, [
            entry.word,
            displayWord(entry),
            entry.translation,
            entry.context,
            entry.sampleUsage,
          ])
        )
        .sort((lhs, rhs) => {
          const wordOrder = dictionarySortKey(lhs).localeCompare(dictionarySortKey(rhs));
          if (wordOrder !== 0) return wordOrder;
          const translationOrder = lhs.translation.localeCompare(rhs.translation);
          if (translationOrder !== 0) return translationOrder;
          return rhs.createdAt - lhs.createdAt;
        }),
    [activeLanguage, normalizedQuery, vocab]
  );

  const sections = useMemo(() => {
    const grouped = new Map<string, WordEntry[]>();
    filteredEntries.forEach((entry) => {
      const key = dictionarySectionTitle(dictionarySortKey(entry));
      grouped.set(key, [...(grouped.get(key) ?? []), entry]);
    });

    return Array.from(grouped.entries()).sort(([lhs], [rhs]) => {
      if (lhs === '#') return 1;
      if (rhs === '#') return -1;
      return lhs.localeCompare(rhs);
    });
  }, [filteredEntries]);

  const sectionIds = new Set(sections.map(([section]) => section));
  const selectedEntry = vocab.find((entry) => entry.id === selectedId) ?? null;

  const handleRefreshBook = async () => {
    setIsRefreshingBook(true);
    try {
      const refreshedCount = await onRefreshWordBook();
      if (refreshedCount > 0) {
        window.alert(t(locale, 'dictionary_refresh_success', { count: refreshedCount }));
      }
    } catch (err) {
      const message = err instanceof Error ? err.message : t(locale, 'dictionary_refresh_failed_body');
      window.alert(message);
    } finally {
      setIsRefreshingBook(false);
    }
  };

  return (
    <div className="mx-auto w-full max-w-6xl px-4 pb-32 pt-6 sm:px-6 lg:px-8">
      <div className="mb-5 flex flex-col gap-4 lg:flex-row lg:items-end lg:justify-between">
        <div>
          <h1 className={`text-3xl font-semibold tracking-tight sm:text-4xl ${isDarkMode ? 'text-slate-50' : 'text-stone-900'}`}>
            {t(locale, 'dictionary_title')}
          </h1>
          <p className={`mt-2 text-sm leading-7 sm:text-base ${isDarkMode ? 'text-slate-400' : 'text-stone-500'}`}>
            {t(locale, 'lexicon_stats', { count: filteredEntries.length })}
          </p>
        </div>

        <div className="flex flex-wrap gap-2">
          <button
            onClick={onNormalizeWords}
            className={`${cardClass} inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium ${isDarkMode ? 'text-slate-200' : 'text-stone-700'}`}
          >
            <DocumentTextIcon className="h-4 w-4" />
            {t(locale, 'dictionary_normalize_action')}
          </button>
          <button
            onClick={handleRefreshBook}
            disabled={isRefreshingBook || vocab.length === 0}
            className={`${cardClass} inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium disabled:cursor-not-allowed disabled:opacity-60 ${isDarkMode ? 'text-slate-200' : 'text-stone-700'}`}
          >
            <ArrowPathIcon className={`h-4 w-4 ${isRefreshingBook ? 'animate-spin' : ''}`} />
            {t(locale, 'dictionary_refresh_action')}
          </button>
          <button
            onClick={() => navigate('/add')}
            className="inline-flex items-center gap-2 rounded-[1.2rem] border border-orange-300 bg-gradient-to-r from-orange-500 to-amber-500 px-4 py-2.5 text-sm font-semibold text-white"
          >
            <PlusIcon className="h-4 w-4" />
            {t(locale, 'dictionary_add_action')}
          </button>
        </div>
      </div>

      {languageOptions.length > 1 && (
        <div className="mb-4 flex gap-2 overflow-x-auto pb-1">
          {languageOptions.map((language) => (
            <button
              key={language}
              onClick={() => setSelectedLanguage(language)}
              className={`shrink-0 rounded-full border px-4 py-2 text-sm transition-colors ${
                activeLanguage === language
                  ? 'border-orange-300 bg-orange-500/10 text-orange-500'
                  : isDarkMode
                    ? 'border-white/10 bg-white/5 text-slate-300 hover:bg-white/10'
                    : 'border-stone-200 bg-white/75 text-stone-700 hover:bg-white'
              }`}
            >
              {learningLanguageLabel(language, locale)}
            </button>
          ))}
        </div>
      )}

      <div className={`${shellClass} overflow-hidden`}>
        <div className="border-b border-white/10 px-4 py-4 sm:px-5">
          <label className={`flex items-center gap-3 rounded-[1.25rem] border px-4 py-3 ${isDarkMode ? 'border-white/10 bg-slate-950/50' : 'border-stone-200 bg-white/90'}`}>
            <MagnifyingGlassIcon className={`h-5 w-5 ${isDarkMode ? 'text-slate-500' : 'text-stone-400'}`} />
            <input
              value={searchText}
              onChange={(event) => setSearchText(event.target.value)}
              placeholder={t(locale, 'dictionary_search_placeholder')}
              className={`w-full bg-transparent outline-none ${isDarkMode ? 'text-slate-100 placeholder:text-slate-500' : 'text-stone-900 placeholder:text-stone-400'}`}
            />
          </label>
        </div>

        {sections.length === 0 ? (
          <div className="px-4 py-16 text-center sm:px-5">
            <div className={`mx-auto max-w-md ${cardClass} px-6 py-8`}>
              <SparklesIcon className={`mx-auto h-8 w-8 ${isDarkMode ? 'text-orange-300' : 'text-orange-500'}`} />
              <p className={`mt-4 text-base font-medium ${isDarkMode ? 'text-slate-100' : 'text-stone-900'}`}>
                {searchText ? t(locale, 'dictionary_empty_filtered') : t(locale, 'empty_knots')}
              </p>
            </div>
          </div>
        ) : (
          <div className="grid gap-0 lg:grid-cols-[1fr_auto]">
            <div className="px-4 py-4 sm:px-5">
              <div className="space-y-6">
                {sections.map(([section, entries]) => (
                  <section key={section} id={`dictionary-section-${section}`}>
                    <div className="mb-2 flex items-center gap-3">
                      <div className={`flex h-8 w-8 items-center justify-center rounded-full text-xs font-semibold ${isDarkMode ? 'bg-orange-400/15 text-orange-200' : 'bg-orange-100 text-orange-700'}`}>
                        {section}
                      </div>
                      <p className={`text-xs font-semibold uppercase tracking-[0.24em] ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                        {entries.length}
                      </p>
                    </div>
                    <div className="space-y-2">
                      {entries.map((entry) => (
                        <button
                          key={entry.id}
                          onClick={() => setSelectedId(entry.id)}
                          className={`${rowClass} block w-full px-4 py-3 text-left transition-colors`}
                        >
                          <div className="flex flex-col gap-2 sm:flex-row sm:items-start sm:justify-between">
                            <div className="min-w-0">
                              <p className={`truncate text-lg font-semibold ${isDarkMode ? 'text-slate-100' : 'text-stone-900'}`}>
                                {displayWord(entry)}
                              </p>
                              <p className="mt-0.5 truncate text-sm font-medium text-orange-500">{entry.translation}</p>
                            </div>
                            <p className={`text-xs ${isDarkMode ? 'text-slate-500' : 'text-stone-500'}`}>
                              {entry.sampleUsage || entry.context || t(locale, 'modal_no_sample')}
                            </p>
                          </div>
                        </button>
                      ))}
                    </div>
                  </section>
                ))}
              </div>
            </div>

            <aside className="hidden border-l border-white/10 px-3 py-4 lg:block">
              <div className="sticky top-5 flex flex-col gap-1">
                {dictionaryAlphabet.concat('#').map((token) => (
                  <button
                    key={token}
                    onClick={() => {
                      const target = document.getElementById(`dictionary-section-${token}`);
                      target?.scrollIntoView({ behavior: 'smooth', block: 'start' });
                    }}
                    disabled={!sectionIds.has(token)}
                    className={`h-7 w-7 rounded-full text-xs font-medium transition-colors ${
                      sectionIds.has(token)
                        ? isDarkMode
                          ? 'text-slate-300 hover:bg-white/10'
                          : 'text-stone-700 hover:bg-stone-100'
                        : 'cursor-not-allowed text-stone-400/50'
                    }`}
                  >
                    {token}
                  </button>
                ))}
              </div>
            </aside>
          </div>
        )}
      </div>

      {selectedEntry && (
        <KnotDetailModal
          entry={selectedEntry}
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
