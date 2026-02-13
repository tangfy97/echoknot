import React, { useMemo, useState, useEffect } from 'react';
import { HashRouter as Router, Routes, Route, Link, useNavigate, useLocation } from 'react-router-dom';
import {
  PlusIcon,
  SparklesIcon,
  Cog6ToothIcon,
  ChevronLeftIcon,
  TrashIcon,
  BoltIcon,
  LinkIcon,
  EyeIcon,
  CalendarDaysIcon,
  MapPinIcon,
  InformationCircleIcon,
  XMarkIcon,
} from '@heroicons/react/24/outline';
import { WordEntry } from './types';
import { expandWord, generateEchoStory, autoFillWord, isQuotaExceededError } from './services/geminiService';
import { AppSettings, loadAppState, saveAppState } from './services/knotStorage';
import { Locale, resolveLocale, t } from './i18n';

const glassCard = 'bg-white/55 backdrop-blur-xl border border-white/65 rounded-3xl shadow-sm';

const formatDate = (ts: number, locale: Locale) =>
  new Date(ts).toLocaleDateString(locale, { month: 'short', day: 'numeric', year: 'numeric' });

const formatTime = (ts: number, locale: Locale) =>
  new Date(ts).toLocaleTimeString(locale, { hour: '2-digit', minute: '2-digit' });

const getAnchor = (entry: WordEntry): string => {
  if (!entry.context?.trim()) return 'No anchor';
  return entry.context.split(/[,.]/)[0].trim() || 'No anchor';
};

const BrandName: React.FC = () => (
  <span className="font-semibold tracking-tight text-gray-900">
    Echo<span className="text-orange-700">knot</span>
  </span>
);

const renderBrandAwareText = (text: string): React.ReactNode => {
  const chunks = text.split(/Echoknot/g);
  if (chunks.length === 1) return text;
  return chunks.flatMap((chunk, idx) =>
    idx === chunks.length - 1 ? [<React.Fragment key={`c-${idx}`}>{chunk}</React.Fragment>] : [<React.Fragment key={`c-${idx}`}>{chunk}</React.Fragment>, <BrandName key={`b-${idx}`} />]
  );
};

const normalizeMarkdownLine = (line: string): string => {
  return line
    .replace(/^#{1,6}\s*/, '')
    .replace(/\*\*(.*?)\*\*/g, '$1')
    .replace(/__(.*?)__/g, '$1')
    .replace(/`([^`]+)`/g, '$1')
    .trim();
};

const splitEchoStory = (story: string): { source: string; english: string } => {
  const separator = /\n\s*#{0,6}\s*English\s*:?\s*\n/i;
  const parts = story.split(separator);
  if (parts.length < 2) {
    return { source: story.trim(), english: '' };
  }
  return { source: parts[0].trim(), english: parts.slice(1).join('\n').trim() };
};

const escapeRegex = (value: string): string => value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

const highlightTerms = (text: string, terms: string[]): React.ReactNode => {
  const uniqueTerms = Array.from(
    new Set(
      terms
        .map((t) => t.trim())
        .filter(Boolean)
        .sort((a, b) => b.length - a.length)
    )
  );

  if (uniqueTerms.length === 0) return text;

  const regex = new RegExp(`(${uniqueTerms.map(escapeRegex).join('|')})`, 'gi');
  const parts = text.split(regex);

  return parts.map((part, idx) => {
    const match = uniqueTerms.some((term) => term.toLowerCase() === part.toLowerCase());
    if (!match) return <React.Fragment key={`t-${idx}`}>{part}</React.Fragment>;
    return (
      <mark
        key={`m-${idx}`}
        className="bg-orange-200/70 text-gray-900 px-1.5 py-0.5 rounded-md border border-orange-300/70"
      >
        {part}
      </mark>
    );
  });
};

const renderStoryContent = (story: string, highlightedWords: string[] = []): React.ReactNode => {
  return story.split('\n').map((line, idx) => {
    const trimmed = line.trim();
    if (!trimmed) {
      return <div key={`sp-${idx}`} className="h-3" />;
    }

    if (/^#{1,6}\s+/.test(trimmed)) {
      return (
        <h3 key={`h-${idx}`} className="text-lg font-semibold text-gray-900 mt-2">
          {normalizeMarkdownLine(trimmed)}
        </h3>
      );
    }

    const bullet = trimmed.match(/^[-*]\s+(.+)$/);
    if (bullet) {
      return (
        <p key={`b-${idx}`} className="text-gray-800 leading-8 flex items-start gap-2">
          <span className="mt-1 text-gray-500">•</span>
          <span>{highlightTerms(normalizeMarkdownLine(bullet[1]), highlightedWords)}</span>
        </p>
      );
    }

    return (
      <p key={`p-${idx}`} className="text-gray-800 leading-8">
        {highlightTerms(normalizeMarkdownLine(trimmed), highlightedWords)}
      </p>
    );
  });
};

const InfoHint: React.FC<{ label: string; text: string }> = ({ label, text }) => {
  const [open, setOpen] = useState(false);
  return (
    <span className="relative inline-flex items-center">
      <button
        type="button"
        onClick={() => setOpen((v) => !v)}
        className="inline-flex items-center justify-center w-5 h-5 rounded-full text-gray-500 hover:text-orange-700 hover:bg-orange-50 transition-colors"
        title={label}
      >
        <InformationCircleIcon className="w-4 h-4" />
      </button>
      {open && (
        <span className="absolute z-20 top-7 right-0 w-64 text-xs leading-6 p-3 rounded-2xl bg-white/90 backdrop-blur border border-gray-200 text-gray-600 shadow-sm">
          {text}
        </span>
      )}
    </span>
  );
};

const AppFooter: React.FC<{ locale: Locale }> = ({ locale }) => {
  return (
    <footer className="px-6 md:px-8 pb-24 pt-6">
      <div className="max-w-4xl mx-auto text-center text-xs text-gray-500 leading-6">
        <p>{t(locale, 'footer_copyright')}</p>
        <p>
          <a
            href="https://tang-spark.no"
            target="_blank"
            rel="noreferrer"
            className="underline decoration-gray-300 hover:decoration-orange-400 hover:text-gray-700 transition-colors"
          >
            {t(locale, 'footer_website', { url: 'tang-spark.no' })}
          </a>
        </p>
      </div>
    </footer>
  );
};

const WalkthroughModal: React.FC<{ onClose: () => void; locale: Locale }> = ({ onClose, locale }) => {
  const [step, setStep] = useState(0);

  const steps: Array<{ title: string; body: string }> = [
    {
      title: t(locale, 'walkthrough_title_1'),
      body: t(locale, 'walkthrough_body_1'),
    },
    {
      title: t(locale, 'walkthrough_title_2'),
      body: t(locale, 'walkthrough_body_2', { brand: 'Echoknot' }),
    },
    {
      title: t(locale, 'walkthrough_title_3'),
      body: t(locale, 'walkthrough_body_3'),
    },
    {
      title: t(locale, 'walkthrough_title_4'),
      body: t(locale, 'walkthrough_body_4'),
    },
  ];

  const isLast = step === steps.length - 1;

  return (
    <div className="fixed inset-0 z-[60] bg-gray-900/45 backdrop-blur-sm flex items-center justify-center p-4">
      <div className={`${glassCard} w-full max-w-xl p-6 md:p-7`}>
        <div className="flex items-start justify-between gap-3 mb-4">
          <div>
            <p className="text-xs uppercase tracking-widest text-gray-500 font-semibold">{t(locale, 'walkthrough_badge')}</p>
            <h3 className="text-2xl font-bold text-gray-900 serif mt-1">{steps[step].title}</h3>
          </div>
          <button onClick={onClose} className="p-2 rounded-xl hover:bg-white/70 border border-white/70 text-gray-500">
            <XMarkIcon className="w-5 h-5" />
          </button>
        </div>

        <p className="text-gray-700 leading-8 text-base">{renderBrandAwareText(steps[step].body)}</p>

        <div className="mt-6 flex items-center justify-between">
          <p className="text-sm text-gray-500">{t(locale, 'walkthrough_step_label', { current: step + 1, total: steps.length })}</p>
          <div className="flex gap-2">
            {step > 0 && (
              <button
                onClick={() => setStep((s) => s - 1)}
                className="px-4 py-2 rounded-xl border border-gray-200 text-gray-700 hover:bg-gray-50 transition-colors"
              >
                {t(locale, 'walkthrough_back')}
              </button>
            )}
            <button
              onClick={() => {
                if (isLast) onClose();
                else setStep((s) => s + 1);
              }}
              className="px-4 py-2 rounded-xl bg-orange-500 text-white border border-orange-400 hover:bg-orange-600 transition-colors"
            >
              {isLast ? renderBrandAwareText(t(locale, 'walkthrough_start', { brand: 'Echoknot' })) : t(locale, 'walkthrough_next')}
            </button>
          </div>
        </div>
      </div>
    </div>
  );
};

const Navigation: React.FC<{ locale: Locale }> = ({ locale }) => {
  const location = useLocation();
  const isActive = (path: string) => location.pathname === path;

  return (
    <nav className="fixed bottom-0 left-0 right-0 bg-white/70 backdrop-blur-xl border-t border-white/70 px-7 py-3.5 flex justify-between items-center z-50 safe-area-bottom shadow-sm">
      <Link to="/" className={`flex flex-col items-center gap-1 transition-colors ${isActive('/') ? 'text-orange-600' : 'text-gray-400 hover:text-gray-600'}`}>
        <LinkIcon className="w-6 h-6" />
        <span className="text-[10px] font-semibold uppercase tracking-wider">{t(locale, 'nav_knots')}</span>
      </Link>
      <Link to="/echo" className={`flex flex-col items-center gap-1 transition-colors ${isActive('/echo') ? 'text-orange-600' : 'text-gray-400 hover:text-gray-600'}`}>
        <SparklesIcon className="w-6 h-6" />
        <span className="text-[10px] font-semibold uppercase tracking-wider">{t(locale, 'nav_echo')}</span>
      </Link>
      <Link
        to="/add"
        className="relative -top-7 flex items-center justify-center w-14 h-14 rounded-full text-white shadow-sm border border-orange-300 bg-gradient-to-br from-orange-500 to-amber-500 transition-transform duration-200 hover:scale-105 active:scale-95"
      >
        <PlusIcon className="w-8 h-8" />
      </Link>
      <Link to="/settings" className={`flex flex-col items-center gap-1 transition-colors ${isActive('/settings') ? 'text-orange-600' : 'text-gray-400 hover:text-gray-600'}`}>
        <Cog6ToothIcon className="w-6 h-6" />
        <span className="text-[10px] font-semibold uppercase tracking-wider">{t(locale, 'nav_settings')}</span>
      </Link>
    </nav>
  );
};

const KnotDetailModal: React.FC<{ entry: WordEntry; onClose: () => void; onDelete: (id: string) => void; locale: Locale }> = ({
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

        <div className="grid grid-cols-2 gap-3 mb-5">
          <div className="bg-white/70 border border-white/70 rounded-2xl p-3.5">
            <p className="text-[11px] uppercase tracking-widest text-gray-500 font-semibold">{t(locale, 'modal_language')}</p>
            <p className="text-gray-900 mt-1">{entry.language}</p>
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

const Dashboard: React.FC<{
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
      const key = groupBy === 'date' ? formatDate(entry.createdAt, locale) : getAnchor(entry);
      const prev = map.get(key) || [];
      prev.push(entry);
      map.set(key, prev);
    });
    return Array.from(map.entries());
  }, [sorted, groupBy]);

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

const AddWord: React.FC<{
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
      if (isQuotaExceededError(err)) {
        onQuotaExceeded();
      }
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
              autoFocus
              className="w-full bg-white/80 border border-white/80 rounded-2xl px-5 py-4 text-2xl font-semibold text-gray-900 focus:border-orange-400 outline-none transition-colors pr-16"
              placeholder={t(locale, 'add_word_hint', { language: targetLanguage })}
              value={word}
              onChange={(e) => setWord(e.target.value)}
            />
            {word && (
              <button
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

const EchoView: React.FC<{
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
        <p className="text-xs text-gray-500 mt-2 leading-6">
          {t(locale, 'echo_min_rule')}
        </p>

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

const SettingsView: React.FC<{
  settings: AppSettings;
  onSaveLanguage: (lang: string) => void;
  onToggleRecentPreview: (next: boolean) => void;
  onToggleStoryCard: (next: boolean) => void;
  onReplayWalkthrough: () => void;
  onSaveAppLanguage: (lang: AppSettings['appLanguage']) => void;
  locale: Locale;
}> = ({ settings, onSaveLanguage, onToggleRecentPreview, onToggleStoryCard, onReplayWalkthrough, onSaveAppLanguage, locale }) => {
  return (
    <div className="px-6 md:px-8 pt-10 pb-32 max-w-3xl mx-auto">
      <h1 className="text-4xl md:text-5xl font-bold text-gray-900 serif mb-9 tracking-tight">{t(locale, 'settings_title')}</h1>

      <div className="space-y-6">
        <section className={`${glassCard} p-6`}>
          <label className="block text-xs font-semibold text-gray-500 uppercase tracking-widest mb-4">{t(locale, 'settings_learning_direction')}</label>
          <div className="grid grid-cols-2 gap-3">
            {['Dutch', 'Spanish', 'French', 'German', 'Japanese', 'Korean', 'Italian', 'Portuguese'].map((l) => (
              <button
                key={l}
                onClick={() => onSaveLanguage(l)}
                className={`py-4 rounded-2xl border text-sm font-semibold tracking-wide transition-colors ${
                  settings.targetLanguage === l
                    ? 'border-orange-300 bg-orange-50 text-orange-800'
                    : 'border-white/80 bg-white/70 text-gray-600 hover:bg-white/85'
                }`}
              >
                {l}
              </button>
            ))}
          </div>
        </section>

        <section className={`${glassCard} p-6`}>
          <h3 className="font-semibold text-lg text-gray-900 mb-1">{t(locale, 'settings_app_language')}</h3>
          <p className="text-sm text-gray-500 mb-3">{t(locale, 'settings_app_language_desc')}</p>
          <div className="grid grid-cols-2 gap-3">
            {[
              { key: 'system', label: t(locale, 'lang_system') },
              { key: 'en', label: t(locale, 'lang_english') },
              { key: 'zh-CN', label: t(locale, 'lang_zh_cn') },
              { key: 'zh-TW', label: t(locale, 'lang_zh_tw') },
            ].map((opt) => (
              <button
                key={opt.key}
                onClick={() => onSaveAppLanguage(opt.key as AppSettings['appLanguage'])}
                className={`py-3 rounded-2xl border text-sm font-semibold tracking-wide transition-colors ${
                  settings.appLanguage === opt.key
                    ? 'border-orange-300 bg-orange-50 text-orange-800'
                    : 'border-white/80 bg-white/70 text-gray-600 hover:bg-white/85'
                }`}
              >
                {opt.label}
              </button>
            ))}
          </div>
        </section>

        <section className={`${glassCard} p-6`}>
          <h3 className="font-semibold text-lg text-gray-900 mb-3">{t(locale, 'settings_dashboard_layout')}</h3>
          <div className="space-y-3">
            <label className="flex items-center justify-between gap-3 rounded-2xl border border-white/80 px-4 py-3 bg-white/60">
              <span>
                <p className="text-gray-900 font-medium">{t(locale, 'settings_recent_preview')}</p>
                <p className="text-sm text-gray-500">{t(locale, 'settings_recent_preview_desc')}</p>
              </span>
              <input type="checkbox" checked={settings.showRecentPreview} onChange={(e) => onToggleRecentPreview(e.target.checked)} className="h-5 w-5 accent-orange-500" />
            </label>

            <label className="flex items-center justify-between gap-3 rounded-2xl border border-white/80 px-4 py-3 bg-white/60">
              <span>
                <p className="text-gray-900 font-medium">{t(locale, 'settings_story_card')}</p>
                <p className="text-sm text-gray-500">{t(locale, 'settings_story_card_desc')}</p>
              </span>
              <input type="checkbox" checked={settings.showStoryCard} onChange={(e) => onToggleStoryCard(e.target.checked)} className="h-5 w-5 accent-orange-500" />
            </label>
          </div>

          <button onClick={onReplayWalkthrough} className="mt-4 px-4 py-2 rounded-xl border border-gray-200 text-sm text-gray-700 hover:bg-white/80 transition-colors">
            {t(locale, 'settings_replay_walkthrough')}
          </button>
        </section>

        <section className={`${glassCard} p-6`}>
          <h3 className="font-semibold text-2xl mb-2 tracking-tight text-gray-900">{t(locale, 'settings_reliability_title')}</h3>
          <p className="text-gray-600 text-sm leading-7">
            {t(locale, 'settings_reliability_body')}
          </p>
        </section>

        <section className="p-6 bg-orange-50/80 backdrop-blur border border-orange-100 rounded-3xl shadow-sm">
          <h3 className="font-semibold text-orange-900 text-lg mb-2">{t(locale, 'settings_cost_title')}</h3>
          <p className="text-sm text-orange-900/90 leading-7">
            {t(locale, 'settings_cost_body')}
          </p>
          {settings.aiQuotaExceeded && (
            <p className="mt-3 text-sm font-semibold text-orange-800">{t(locale, 'settings_cost_quota')}</p>
          )}
        </section>
      </div>
    </div>
  );
};

export default function App() {
  const [vocab, setVocab] = useState<WordEntry[]>([]);
  const [settings, setSettings] = useState<AppSettings>({
    targetLanguage: 'Dutch',
    aiQuotaExceeded: false,
    showRecentPreview: true,
    onboardingSeen: false,
    showStoryCard: true,
    appLanguage: 'system',
  });
  const [initialized, setInitialized] = useState(false);
  const [showWalkthrough, setShowWalkthrough] = useState(false);
  const locale = resolveLocale(settings.appLanguage);

  useEffect(() => {
    const init = async () => {
      const state = await loadAppState();
      setVocab(state.vocab);
      setSettings(state.settings);
      setInitialized(true);
      if (!state.settings.onboardingSeen) {
        setShowWalkthrough(true);
      }
    };
    init();
  }, []);

  useEffect(() => {
    if (!initialized) return;
    saveAppState({ vocab, settings });
  }, [vocab, settings, initialized]);

  const markAIQuotaExceeded = () => setSettings((prev) => ({ ...prev, aiQuotaExceeded: true }));

  const closeWalkthrough = () => {
    setShowWalkthrough(false);
    setSettings((prev) => ({ ...prev, onboardingSeen: true }));
  };

  const replayWalkthrough = () => {
    setShowWalkthrough(true);
  };

  const addWord = async (entry: Omit<WordEntry, 'id' | 'createdAt'>) => {
    const newEntry: WordEntry = {
      ...entry,
      id: crypto.randomUUID(),
      createdAt: Date.now(),
    };

    setVocab((prev) => [newEntry, ...prev]);

    try {
      const expansion = await expandWord(newEntry.word, newEntry.language);
      setVocab((prev) => prev.map((v) => (v.id === newEntry.id ? { ...v, aiExpansion: expansion } : v)));
    } catch (err) {
      if (isQuotaExceededError(err)) markAIQuotaExceeded();
      console.error('Linguistic expansion failed', err);
    }
  };

  const deleteWord = (id: string) => {
    if (window.confirm(t(locale, 'confirm_delete'))) {
      setVocab((prev) => prev.filter((v) => v.id !== id));
    }
  };

  return (
    <Router>
      <div className="relative min-h-screen text-gray-900 pb-20 overflow-x-hidden">
        <div className="fixed inset-0 -z-10 bg-gradient-to-br from-gray-100 via-indigo-50/60 to-gray-200" />
        <div className="fixed -z-10 top-[-120px] left-[-120px] w-[380px] h-[380px] rounded-full bg-orange-200/30 blur-3xl" />
        <div className="fixed -z-10 bottom-[-140px] right-[-100px] w-[360px] h-[360px] rounded-full bg-sky-200/30 blur-3xl" />

        <Routes>
          <Route
            path="/"
            element={
              <Dashboard
                vocab={vocab}
                onDelete={deleteWord}
                showRecentPreview={settings.showRecentPreview}
                showStoryCard={settings.showStoryCard}
                onHideStoryCard={() => setSettings((prev) => ({ ...prev, showStoryCard: false }))}
                onReplayWalkthrough={replayWalkthrough}
                locale={locale}
              />
            }
          />
          <Route
            path="/add"
            element={
              <AddWord
                onAdd={addWord}
                aiQuotaExceeded={settings.aiQuotaExceeded}
                onQuotaExceeded={markAIQuotaExceeded}
                targetLanguage={settings.targetLanguage}
                locale={locale}
              />
            }
          />
          <Route
            path="/echo"
            element={<EchoView vocab={vocab} aiQuotaExceeded={settings.aiQuotaExceeded} onQuotaExceeded={markAIQuotaExceeded} targetLanguage={settings.targetLanguage} locale={locale} />}
          />
          <Route
            path="/settings"
            element={
              <SettingsView
                settings={settings}
                onSaveLanguage={(lang) => setSettings((prev) => ({ ...prev, targetLanguage: lang }))}
                onToggleRecentPreview={(next) => setSettings((prev) => ({ ...prev, showRecentPreview: next }))}
                onToggleStoryCard={(next) => setSettings((prev) => ({ ...prev, showStoryCard: next }))}
                onReplayWalkthrough={replayWalkthrough}
                onSaveAppLanguage={(lang) => setSettings((prev) => ({ ...prev, appLanguage: lang }))}
                locale={locale}
              />
            }
          />
        </Routes>
        <AppFooter locale={locale} />
        <Navigation locale={locale} />

        {showWalkthrough && <WalkthroughModal onClose={closeWalkthrough} locale={locale} />}
      </div>
    </Router>
  );
}
