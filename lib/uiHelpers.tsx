import React from 'react';
import { WordEntry } from '../types';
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
] as const;

export const formatDate = (ts: number, locale: Locale) =>
  new Date(ts).toLocaleDateString(locale, { month: 'short', day: 'numeric', year: 'numeric' });

export const formatTime = (ts: number, locale: Locale) =>
  new Date(ts).toLocaleTimeString(locale, { hour: '2-digit', minute: '2-digit' });

export const getAnchor = (entry: WordEntry): string => {
  if (!entry.context?.trim()) return 'No anchor';
  return entry.context.split(/[,.]/)[0].trim() || 'No anchor';
};

export const BrandName: React.FC = () => (
  <span className="font-semibold tracking-tight text-gray-900">
    Echo<span className="text-orange-700">knot</span>
  </span>
);

export const learningLanguageLabel = (language: string, locale: Locale): string => {
  const dict: Record<string, { en: string; 'zh-CN': string; 'zh-TW': string }> = {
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
  };
  const key = locale === 'zh-CN' || locale === 'zh-TW' ? locale : 'en';
  return dict[language]?.[key] || language;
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

export const splitEchoStory = (story: string): { source: string; english: string } => {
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

export const renderStoryContent = (story: string, highlightedWords: string[] = []): React.ReactNode => {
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
