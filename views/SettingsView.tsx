import React from 'react';
import { AppSettings } from '../services/knotStorage';
import { Locale, t } from '../i18n';
import { LEARNING_LANGUAGE_OPTIONS, learningLanguageLabel } from '../lib/uiHelpers';

const glassCard = 'bg-white/55 backdrop-blur-xl border border-white/65 rounded-3xl shadow-sm';

export const SettingsView: React.FC<{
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
          <select
            data-tour="settings-learning-language"
            value={settings.targetLanguage}
            onChange={(e) => onSaveLanguage(e.target.value)}
            className="w-full rounded-2xl border border-white/80 bg-white/80 px-4 py-3 text-gray-800 focus:outline-none focus:ring-2 focus:ring-orange-300"
          >
            {LEARNING_LANGUAGE_OPTIONS.map((l) => (
              <option key={l} value={l}>
                {learningLanguageLabel(l, locale)}
              </option>
            ))}
          </select>
        </section>

        <section className={`${glassCard} p-6`}>
          <h3 className="font-semibold text-lg text-gray-900 mb-1">{t(locale, 'settings_app_language')}</h3>
          <p className="text-sm text-gray-500 mb-3">{t(locale, 'settings_app_language_desc')}</p>
          <select
            data-tour="settings-app-language"
            value={settings.appLanguage}
            onChange={(e) => onSaveAppLanguage(e.target.value as AppSettings['appLanguage'])}
            className="w-full rounded-2xl border border-white/80 bg-white/80 px-4 py-3 text-gray-800 focus:outline-none focus:ring-2 focus:ring-orange-300"
          >
            <option value="system">{t(locale, 'lang_system')}</option>
            <option value="en">{t(locale, 'lang_english')}</option>
            <option value="zh-CN">{t(locale, 'lang_zh_cn')}</option>
            <option value="zh-TW">{t(locale, 'lang_zh_tw')}</option>
            <option value="nb-NO">{t(locale, 'lang_norwegian')}</option>
          </select>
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
          <p className="text-gray-600 text-sm leading-7">{t(locale, 'settings_reliability_body')}</p>
        </section>

        <section className="p-6 bg-orange-50/80 backdrop-blur border border-orange-100 rounded-3xl shadow-sm">
          <h3 className="font-semibold text-orange-900 text-lg mb-2">{t(locale, 'settings_cost_title')}</h3>
          <p className="text-sm text-orange-900/90 leading-7">{t(locale, 'settings_cost_body')}</p>
          {settings.aiQuotaExceeded && (
            <p className="mt-3 text-sm font-semibold text-orange-800">{t(locale, 'settings_cost_quota')}</p>
          )}
        </section>
      </div>
    </div>
  );
};
