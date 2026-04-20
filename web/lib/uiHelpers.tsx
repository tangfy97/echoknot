import React from 'react';
import { AppFontScale, AppProficiencyLevel, AppThemeMode, EchoStory, WordEntry, WordGrammarInfo, WordPartOfSpeech } from '../types';
import { Locale } from '../i18n';

export const LEARNING_LANGUAGE_OPTIONS = [
  'Dutch',
  'Spanish',
  'French',
  'German',
  'Japanese',
  'Korean',
  'Italian',
  'Portuguese',
  'Chinese',
  'Norwegian',
  'Swedish',
  'English',
] as const;

export const dictionaryAlphabet = Array.from('ABCDEFGHIJKLMNOPQRSTUVWXYZ');

const nounArticlePrefixLanguages = new Set([
  'Dutch',
  'French',
  'German',
  'Italian',
  'Spanish',
  'Portuguese',
  'Norwegian',
  'Swedish',
]);

const reflexivePronounPrefixes: Record<string, string[]> = {
  Dutch: ['zich'],
  German: ['sich'],
  French: ['se', "s'"],
  Norwegian: ['seg'],
  Swedish: ['sig'],
};

const learningLanguageLabels: Record<string, { en: string; 'zh-CN': string; 'zh-TW': string }> = {
  Dutch: { en: 'Dutch', 'zh-CN': '荷兰语', 'zh-TW': '荷蘭語' },
  Spanish: { en: 'Spanish', 'zh-CN': '西班牙语', 'zh-TW': '西班牙語' },
  French: { en: 'French', 'zh-CN': '法语', 'zh-TW': '法語' },
  German: { en: 'German', 'zh-CN': '德语', 'zh-TW': '德語' },
  Japanese: { en: 'Japanese', 'zh-CN': '日语', 'zh-TW': '日語' },
  Korean: { en: 'Korean', 'zh-CN': '韩语', 'zh-TW': '韓語' },
  Italian: { en: 'Italian', 'zh-CN': '意大利语', 'zh-TW': '義大利語' },
  Portuguese: { en: 'Portuguese', 'zh-CN': '葡萄牙语', 'zh-TW': '葡萄牙語' },
  Chinese: { en: 'Chinese', 'zh-CN': '中文', 'zh-TW': '中文' },
  Norwegian: { en: 'Norwegian', 'zh-CN': '挪威语', 'zh-TW': '挪威語' },
  Swedish: { en: 'Swedish', 'zh-CN': '瑞典语', 'zh-TW': '瑞典語' },
  English: { en: 'English', 'zh-CN': '英语', 'zh-TW': '英語' },
};

const partOfSpeechLabels: Record<WordPartOfSpeech, { en: string; 'zh-CN': string; 'zh-TW': string }> = {
  noun: { en: 'Noun', 'zh-CN': '名词', 'zh-TW': '名詞' },
  verb: { en: 'Verb', 'zh-CN': '动词', 'zh-TW': '動詞' },
  adjective: { en: 'Adjective', 'zh-CN': '形容词', 'zh-TW': '形容詞' },
  adverb: { en: 'Adverb', 'zh-CN': '副词', 'zh-TW': '副詞' },
  pronoun: { en: 'Pronoun', 'zh-CN': '代词', 'zh-TW': '代詞' },
  preposition: { en: 'Preposition', 'zh-CN': '介词', 'zh-TW': '介詞' },
  conjunction: { en: 'Conjunction', 'zh-CN': '连词', 'zh-TW': '連詞' },
  determiner: { en: 'Determiner', 'zh-CN': '限定词', 'zh-TW': '限定詞' },
  interjection: { en: 'Interjection', 'zh-CN': '感叹词', 'zh-TW': '感嘆詞' },
  numeral: { en: 'Numeral', 'zh-CN': '数词', 'zh-TW': '數詞' },
  particle: { en: 'Particle', 'zh-CN': '助词', 'zh-TW': '助詞' },
  phrase: { en: 'Phrase', 'zh-CN': '短语', 'zh-TW': '片語' },
  other: { en: 'Other', 'zh-CN': '其他', 'zh-TW': '其他' },
};

const normalizeForSearch = (value: string): string =>
  value
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .trim();

export const fontScaleFactor = (fontScale: AppFontScale): number => {
  switch (fontScale) {
    case 'large':
      return 1.12;
    case 'largest':
      return 1.24;
    default:
      return 1;
  }
};

export const fontScaleLabel = (fontScale: AppFontScale): string => {
  switch (fontScale) {
    case 'large':
      return 'Large';
    case 'largest':
      return 'Largest';
    default:
      return 'Standard';
  }
};

export const proficiencyLabel = (level: AppProficiencyLevel): string => {
  switch (level) {
    case 'intermediateB1B2':
      return 'Intermediate (B1-B2)';
    case 'advancedC1':
      return 'Advanced (C1)';
    default:
      return 'Beginner (A2)';
  }
};

export const themeModeLabel = (mode: AppThemeMode): string => {
  switch (mode) {
    case 'light':
      return 'Light';
    case 'dark':
      return 'Dark';
    default:
      return 'System';
  }
};

export const contextHints = (locale: Locale): string[] => {
  switch (locale) {
    case 'zh-CN':
      return ['在地铁通勤时', '在咖啡店排队时', '在工作会议中', '在 YouTube 视频里', '在播客里', '和朋友聊天时'];
    case 'zh-TW':
      return ['在捷運通勤時', '在咖啡店排隊時', '在工作會議中', '在 YouTube 影片裡', '在 Podcast 裡', '和朋友聊天時'];
    default:
      return ['On the train commute', 'In a cafe queue', 'During a work meeting', 'From a YouTube video', 'From a podcast episode', 'While texting a friend'];
  }
};

export const learnerTranslationLanguageLabel = (locale: Locale): string => {
  switch (locale) {
    case 'zh-CN':
      return '简体中文';
    case 'zh-TW':
      return '繁體中文';
    default:
      return 'English';
  }
};

export const formatDate = (ts: number, locale: Locale) =>
  new Date(ts).toLocaleDateString(locale, { month: 'short', day: 'numeric', year: 'numeric' });

export const formatTime = (ts: number, locale: Locale) =>
  new Date(ts).toLocaleTimeString(locale, { hour: '2-digit', minute: '2-digit' });

export const getAnchor = (entry: WordEntry): string => {
  if (!entry.context?.trim()) return 'No anchor';
  return entry.context.split(/[,.]/)[0].trim() || 'No anchor';
};

export const learningLanguageLabel = (language: string, locale: Locale): string => {
  const key = locale === 'zh-CN' || locale === 'zh-TW' ? locale : 'en';
  return learningLanguageLabels[language]?.[key] || language;
};

export const wordPartOfSpeechLabel = (partOfSpeech: WordPartOfSpeech, locale: Locale): string => {
  const key = locale === 'zh-CN' || locale === 'zh-TW' ? locale : 'en';
  return partOfSpeechLabels[partOfSpeech]?.[key] || partOfSpeech;
};

export const relativeTimeLabel = (ts: number, locale: Locale): string => {
  const diffMs = Date.now() - ts;
  const diffMins = Math.floor(diffMs / 60000);
  if (diffMins <= 1) {
    return locale === 'zh-CN' ? '刚刚记录' : locale === 'zh-TW' ? '剛剛記錄' : 'Captured just now';
  }
  if (diffMins < 60) {
    return locale === 'zh-CN'
      ? `${diffMins} 分钟前记录`
      : locale === 'zh-TW'
        ? `${diffMins} 分鐘前記錄`
        : `Captured ${diffMins} min ago`;
  }
  const diffHours = Math.floor(diffMins / 60);
  if (diffHours < 24) {
    return locale === 'zh-CN'
      ? `${diffHours} 小时前记录`
      : locale === 'zh-TW'
        ? `${diffHours} 小時前記錄`
        : `Captured ${diffHours}h ago`;
  }
  const diffDays = Math.floor(diffHours / 24);
  return locale === 'zh-CN'
    ? `${diffDays} 天前记录`
    : locale === 'zh-TW'
      ? `${diffDays} 天前記錄`
      : `Captured ${diffDays} day${diffDays === 1 ? '' : 's'} ago`;
};

export const displayWord = (entry: WordEntry): string => {
  const article = entry.grammar?.article?.trim();
  if (!article || entry.grammar?.partOfSpeech !== 'noun') return entry.word;
  return nounArticlePrefixLanguages.has(entry.language) ? `${article} ${entry.word}` : `${entry.word} (${article})`;
};

export const dictionarySortKey = (entry: WordEntry): string => {
  let key = displayWord(entry);
  const prefixes = reflexivePronounPrefixes[entry.language];
  if (prefixes) {
    for (const prefix of prefixes) {
      const candidate = `${prefix} `;
      if (key.toLowerCase().startsWith(candidate.toLowerCase())) {
        key = key.slice(candidate.length);
        break;
      }
    }
  }
  return key;
};

export const dictionarySectionTitle = (word: string): string => {
  const folded = normalizeForSearch(word).toUpperCase();
  const first = folded[0];
  return first && /[A-Z]/.test(first) ? first : '#';
};

export const normalizedFirstLetterQuery = (query: string): string => normalizeForSearch(query);

export const matchesFirstLetterQuery = (normalizedQuery: string, fields: Array<string | undefined>): boolean => {
  if (!normalizedQuery) return true;
  const haystack = fields
    .filter(Boolean)
    .map((value) => normalizeForSearch(value || ''))
    .join(' ');
  return normalizedQuery
    .split(/\s+/)
    .filter(Boolean)
    .every((token) => haystack.includes(token));
};

export const grammarItems = (grammar?: WordGrammarInfo, locale: Locale = 'en'): Array<{ label: string; value: string }> => {
  if (!grammar) return [];
  return [
    grammar.partOfSpeech ? { label: 'Part of speech', value: wordPartOfSpeechLabel(grammar.partOfSpeech, locale) } : null,
    grammar.article ? { label: 'Article', value: grammar.article } : null,
    grammar.headlineInfo ? { label: 'Headline', value: grammar.headlineInfo } : null,
    grammar.briefHint ? { label: 'Hint', value: grammar.briefHint } : null,
    grammar.pluralForm ? { label: 'Plural', value: grammar.pluralForm } : null,
    grammar.presentForm ? { label: 'Present', value: grammar.presentForm } : null,
    grammar.pastForm ? { label: 'Past', value: grammar.pastForm } : null,
    grammar.pastParticiple ? { label: 'Past participle', value: grammar.pastParticiple } : null,
    grammar.comparativeForm ? { label: 'Comparative', value: grammar.comparativeForm } : null,
    grammar.superlativeForm ? { label: 'Superlative', value: grammar.superlativeForm } : null,
  ].filter(Boolean) as Array<{ label: string; value: string }>;
};

export const splitEchoStory = (story: string): { source: string; english: string } => {
  const separator = /\n\s*#{0,6}\s*(?:English|Translation|翻译|翻譯|简体中文翻译|繁體中文翻譯)\s*:?\s*\n/i;
  const parts = story.split(separator);
  if (parts.length < 2) {
    return { source: story.trim(), english: '' };
  }
  return { source: parts[0].trim(), english: parts.slice(1).join('\n').trim() };
};

export const makeEchoStory = (story: string, language: string, words: WordEntry[]): EchoStory => {
  const parsed = splitEchoStory(story);
  return {
    id: crypto.randomUUID(),
    language,
    sourceStory: parsed.source,
    englishStory: parsed.english,
    selectedWordIDs: words.map((word) => word.id),
    selectedWords: words.map((word) => word.word),
    createdAt: Date.now(),
  };
};

export const renderBrandAwareText = (text: string): React.ReactNode => {
  const chunks = text.split(/Echoknot/g);
  if (chunks.length === 1) return text;
  return chunks.flatMap((chunk, idx) =>
    idx === chunks.length - 1
      ? [<React.Fragment key={`c-${idx}`}>{chunk}</React.Fragment>]
      : [<React.Fragment key={`c-${idx}`}>{chunk}</React.Fragment>, <BrandName key={`b-${idx}`} />]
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

const escapeRegex = (value: string): string => value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

const highlightTerms = (text: string, terms: string[], isDarkMode: boolean): React.ReactNode => {
  const uniqueTerms = Array.from(
    new Set(
      terms
        .map((term) => term.trim())
        .filter(Boolean)
        .sort((lhs, rhs) => rhs.length - lhs.length)
    )
  );

  if (uniqueTerms.length === 0) return text;

  const regex = new RegExp(`(${uniqueTerms.map(escapeRegex).join('|')})`, 'gi');
  return text.split(regex).map((part, idx) => {
    const match = uniqueTerms.some((term) => term.toLowerCase() === part.toLowerCase());
    if (!match) return <React.Fragment key={`t-${idx}`}>{part}</React.Fragment>;
    return (
      <mark
        key={`m-${idx}`}
        className={
          isDarkMode
            ? 'rounded-md border border-orange-300/40 bg-orange-400/20 px-1.5 py-0.5 text-orange-100'
            : 'rounded-md border border-orange-300/70 bg-orange-200/70 px-1.5 py-0.5 text-stone-900'
        }
      >
        {part}
      </mark>
    );
  });
};

export const renderStoryContent = (
  story: string,
  highlightedWords: string[] = [],
  isDarkMode = false
): React.ReactNode => {
  return story.split('\n').map((line, idx) => {
    const trimmed = line.trim();
    if (!trimmed) {
      return <div key={`sp-${idx}`} className="h-3" />;
    }

    if (/^#{1,6}\s+/.test(trimmed)) {
      return (
        <h3 key={`h-${idx}`} className={`mt-2 text-lg font-semibold ${isDarkMode ? 'text-slate-100' : 'text-stone-900'}`}>
          {normalizeMarkdownLine(trimmed)}
        </h3>
      );
    }

    const bullet = trimmed.match(/^[-*]\s+(.+)$/);
    if (bullet) {
      return (
        <p key={`b-${idx}`} className={`flex items-start gap-2 leading-8 ${isDarkMode ? 'text-slate-200' : 'text-stone-800'}`}>
          <span className={`mt-1 ${isDarkMode ? 'text-slate-500' : 'text-stone-400'}`}>•</span>
          <span>{highlightTerms(normalizeMarkdownLine(bullet[1]), highlightedWords, isDarkMode)}</span>
        </p>
      );
    }

    return (
      <p key={`p-${idx}`} className={`leading-8 ${isDarkMode ? 'text-slate-200' : 'text-stone-800'}`}>
        {highlightTerms(normalizeMarkdownLine(trimmed), highlightedWords, isDarkMode)}
      </p>
    );
  });
};

export const BrandName: React.FC = () => (
  <span className="font-semibold tracking-tight text-stone-900 dark:text-stone-100">
    Echo<span className="text-orange-700 dark:text-orange-300">knot</span>
  </span>
);
