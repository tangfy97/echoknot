import React from 'react';
import { ArrowDownTrayIcon, CloudArrowUpIcon, DocumentArrowDownIcon, MoonIcon, SunIcon } from '@heroicons/react/24/outline';
import { Locale, t } from '../i18n';
import { fontScaleLabel, proficiencyLabel, themeModeLabel } from '../lib/uiHelpers';
import { AppFontScale, AppProficiencyLevel, AppSettings, AppThemeMode } from '../types';

const proficiencyOptions: AppProficiencyLevel[] = ['beginnerA2', 'intermediateB1B2', 'advancedC1'];
const themeOptions: AppThemeMode[] = ['system', 'light', 'dark'];
const fontOptions: AppFontScale[] = ['standard', 'large', 'largest'];

export const SettingsView: React.FC<{
  settings: AppSettings;
  knotCount: number;
  favoriteEchoCount: number;
  remainingDailyAutoFills: number;
  remainingDailyEchos: number;
  onSaveLanguage: (lang: string) => void;
  onToggleRecentPreview: (next: boolean) => void;
  onReplayWalkthrough: () => void;
  onSaveAppLanguage: (lang: AppSettings['appLanguage']) => void;
  onSaveThemeMode: (mode: AppThemeMode) => void;
  onSaveFontScale: (scale: AppFontScale) => void;
  onSaveProficiencyLevel: (level: AppProficiencyLevel) => void;
  onSaveEchoSentenceLimit: (count: number) => void;
  onSaveRecentKnotsLimit: (count: number) => void;
  onSaveAllKnotsCollapsedLimit: (count: number) => void;
  onExportJson: () => void;
  onExportPdf: () => boolean;
  onResetAllData: () => void;
  locale: Locale;
  isDarkMode: boolean;
}> = ({
  settings,
  knotCount,
  favoriteEchoCount,
  remainingDailyAutoFills,
  remainingDailyEchos,
  onSaveLanguage,
  onToggleRecentPreview,
  onReplayWalkthrough,
  onSaveAppLanguage,
  onSaveThemeMode,
  onSaveFontScale,
  onSaveProficiencyLevel,
  onSaveEchoSentenceLimit,
  onSaveRecentKnotsLimit,
  onSaveAllKnotsCollapsedLimit,
  onExportJson,
  onExportPdf,
  onResetAllData,
  locale,
  isDarkMode,
}) => {
  const cardClass = isDarkMode
    ? 'rounded-[1.75rem] border border-white/10 bg-white/5 p-6'
    : 'rounded-[1.75rem] border border-white/80 bg-white/75 p-6 shadow-[0_24px_60px_-34px_rgba(15,23,42,0.3)]';
  const rowClass = isDarkMode
    ? 'rounded-2xl border border-white/10 bg-white/5 px-4 py-3'
    : 'rounded-2xl border border-slate-200 bg-white/78 px-4 py-3';

  const exportPdf = () => {
    if (!onExportPdf()) {
      alert(t(locale, 'settings_export_failed_body'));
    }
  };

  return (
    <div className="mx-auto max-w-4xl px-6 pb-32 pt-10 md:px-8">
      <header className="mb-8">
        <h1 className={`text-4xl font-bold tracking-tight md:text-5xl ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{t(locale, 'settings_title')}</h1>
        <p className={`mt-2 text-sm leading-7 md:text-base ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>
          {settings.targetLanguage} · {proficiencyLabel(settings.proficiencyLevel)} · {themeModeLabel(settings.themeMode)}
        </p>
      </header>

      <div className="space-y-6">
        <section className={cardClass}>
          <div className="mb-4 flex items-start justify-between gap-4">
            <div>
              <p className={`text-xs font-semibold uppercase tracking-[0.24em] ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{t(locale, 'settings_account_title')}</p>
              <h2 className={`mt-2 text-2xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{t(locale, 'settings_premium_signed_out_headline')}</h2>
            </div>
            <span className="rounded-full border border-orange-300 bg-orange-500/10 px-3 py-1.5 text-xs font-semibold uppercase tracking-[0.18em] text-orange-500">
              {t(locale, 'settings_premium_active_badge')}
            </span>
          </div>
          <p className={`max-w-2xl text-sm leading-7 ${isDarkMode ? 'text-slate-400' : 'text-slate-600'}`}>{t(locale, 'settings_account_locked_body')}</p>
          <p className={`mt-2 text-sm ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{t(locale, 'settings_backup_coming_soon')}</p>
          <div className="mt-4 grid gap-2 md:grid-cols-3">
            {[t(locale, 'settings_premium_benefit_1'), t(locale, 'settings_premium_benefit_2'), t(locale, 'settings_premium_benefit_3')].map((benefit) => (
              <div key={benefit} className={rowClass}>
                <p className={`text-sm ${isDarkMode ? 'text-slate-300' : 'text-slate-700'}`}>{benefit}</p>
              </div>
            ))}
          </div>
          <div className="mt-4 flex flex-wrap gap-3">
            <button disabled className="cursor-not-allowed rounded-2xl border border-white/10 bg-slate-500/20 px-4 py-2.5 text-sm font-medium text-slate-400">
              <CloudArrowUpIcon className="mr-2 inline h-4 w-4" />
              {t(locale, 'settings_account_sign_in_apple')}
            </button>
            <button disabled className="cursor-not-allowed rounded-2xl border border-white/10 bg-slate-500/20 px-4 py-2.5 text-sm font-medium text-slate-400">
              {t(locale, 'settings_account_sync_now')}
            </button>
          </div>
        </section>

        <section className={cardClass}>
          <h2 className={`mb-4 text-xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{t(locale, 'settings_ai_usage')}</h2>
          <div className="grid gap-3 md:grid-cols-2">
            <div className={rowClass}>
              <p className={`text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{t(locale, 'settings_ai_autofill_label')}</p>
              <p className={`mt-1 text-lg font-semibold ${isDarkMode ? 'text-slate-100' : 'text-slate-900'}`}>{t(locale, 'ai_autofill_remaining', { count: remainingDailyAutoFills })}</p>
            </div>
            <div className={rowClass}>
              <p className={`text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{t(locale, 'settings_ai_echo_label')}</p>
              <p className={`mt-1 text-lg font-semibold ${isDarkMode ? 'text-slate-100' : 'text-slate-900'}`}>{t(locale, 'ai_echo_remaining', { count: remainingDailyEchos })}</p>
            </div>
          </div>
          <p className={`mt-3 text-xs ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>{t(locale, 'settings_ai_usage_caption')}</p>
        </section>

        <section className={cardClass}>
          <h2 className={`mb-4 text-xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{t(locale, 'settings_section_learning')}</h2>
          <div className="grid gap-3 md:grid-cols-2">
            <label className={rowClass}>
              <span className={`mb-2 block text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{t(locale, 'settings_learning_direction')}</span>
              <select value={settings.targetLanguage} onChange={(event) => onSaveLanguage(event.target.value)} className="w-full bg-transparent outline-none">
                {['Dutch', 'Swedish', 'Spanish', 'French', 'German', 'Japanese', 'Korean', 'Italian', 'Portuguese', 'Chinese', 'Norwegian'].map((language) => (
                  <option key={language} value={language}>
                    {language}
                  </option>
                ))}
              </select>
            </label>
            <label className={rowClass}>
              <span className={`mb-2 block text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{t(locale, 'settings_proficiency_level')}</span>
              <select value={settings.proficiencyLevel} onChange={(event) => onSaveProficiencyLevel(event.target.value as AppProficiencyLevel)} className="w-full bg-transparent outline-none">
                {proficiencyOptions.map((option) => (
                  <option key={option} value={option}>
                    {proficiencyLabel(option)}
                  </option>
                ))}
              </select>
            </label>
            <label className={rowClass}>
              <span className={`mb-2 block text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{t(locale, 'settings_echo_sentence_limit')}</span>
              <select value={settings.echoSentenceLimit} onChange={(event) => onSaveEchoSentenceLimit(Number(event.target.value))} className="w-full bg-transparent outline-none">
                {Array.from({ length: 6 }, (_, index) => index + 5).map((count) => (
                  <option key={count} value={count}>
                    {t(locale, 'settings_echo_sentence_limit_value', { count })}
                  </option>
                ))}
              </select>
            </label>
          </div>
        </section>

        <section className={cardClass}>
          <h2 className={`mb-4 text-xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{t(locale, 'settings_theme')}</h2>
          <div className="grid gap-3 md:grid-cols-2">
            <label className={rowClass}>
              <span className={`mb-2 block text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{t(locale, 'settings_theme')}</span>
              <select value={settings.themeMode} onChange={(event) => onSaveThemeMode(event.target.value as AppThemeMode)} className="w-full bg-transparent outline-none">
                {themeOptions.map((option) => (
                  <option key={option} value={option}>
                    {themeModeLabel(option)}
                  </option>
                ))}
              </select>
            </label>
            <label className={rowClass}>
              <span className={`mb-2 block text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{t(locale, 'settings_font_scale')}</span>
              <select value={settings.fontScale} onChange={(event) => onSaveFontScale(event.target.value as AppFontScale)} className="w-full bg-transparent outline-none">
                {fontOptions.map((option) => (
                  <option key={option} value={option}>
                    {fontScaleLabel(option)}
                  </option>
                ))}
              </select>
            </label>
            <label className={rowClass}>
              <span className={`mb-2 block text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{t(locale, 'settings_app_language')}</span>
              <select value={settings.appLanguage} onChange={(event) => onSaveAppLanguage(event.target.value as AppSettings['appLanguage'])} className="w-full bg-transparent outline-none">
                <option value="system">{t(locale, 'lang_system')}</option>
                <option value="en">{t(locale, 'lang_english')}</option>
                <option value="zh-CN">{t(locale, 'lang_zh_cn')}</option>
                <option value="zh-TW">{t(locale, 'lang_zh_tw')}</option>
              </select>
            </label>
            <div className={`${rowClass} flex items-center gap-3`}>
              {isDarkMode ? <MoonIcon className="h-5 w-5 text-orange-400" /> : <SunIcon className="h-5 w-5 text-orange-500" />}
              <p className={`text-sm ${isDarkMode ? 'text-slate-300' : 'text-slate-700'}`}>{t(locale, 'settings_theme_desc')}</p>
            </div>
          </div>
        </section>

        <section className={cardClass}>
          <h2 className={`mb-4 text-xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{t(locale, 'settings_dashboard_layout')}</h2>
          <div className="grid gap-3 md:grid-cols-2">
            <label className={`${rowClass} flex items-center justify-between gap-4`}>
              <span>
                <p className={`font-medium ${isDarkMode ? 'text-slate-100' : 'text-slate-900'}`}>{t(locale, 'settings_recent_preview')}</p>
                <p className={`mt-1 text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{t(locale, 'settings_recent_preview_desc')}</p>
              </span>
              <input type="checkbox" checked={settings.showRecentPreview} onChange={(event) => onToggleRecentPreview(event.target.checked)} className="h-5 w-5 accent-orange-500" />
            </label>
            <label className={rowClass}>
              <span className={`mb-2 block text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>Recent preview count</span>
              <select value={settings.recentKnotsVisibleCount} onChange={(event) => onSaveRecentKnotsLimit(Number(event.target.value))} className="w-full bg-transparent outline-none">
                {[1, 2, 3, 4, 5].map((count) => (
                  <option key={count} value={count}>{count} knots</option>
                ))}
              </select>
            </label>
            <label className={rowClass}>
              <span className={`mb-2 block text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>Collapsed all-knots count</span>
              <select value={settings.allKnotsCollapsedCount} onChange={(event) => onSaveAllKnotsCollapsedLimit(Number(event.target.value))} className="w-full bg-transparent outline-none">
                {[5, 8, 10, 15, 20, 30].map((count) => (
                  <option key={count} value={count}>{count} knots</option>
                ))}
              </select>
            </label>
            <button onClick={onReplayWalkthrough} className={`${rowClass} text-left`}>
              <p className={`font-medium ${isDarkMode ? 'text-slate-100' : 'text-slate-900'}`}>{t(locale, 'settings_replay_walkthrough')}</p>
              <p className={`mt-1 text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>Replay the first-run guidance with current settings.</p>
            </button>
          </div>
        </section>

        <section className={cardClass}>
          <h2 className={`mb-4 text-xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{t(locale, 'settings_section_data')}</h2>
          <div className="grid gap-3 md:grid-cols-2">
            <button onClick={onExportJson} className={`${rowClass} text-left transition-colors hover:border-orange-300`}>
              <DocumentArrowDownIcon className="mb-3 h-5 w-5 text-orange-500" />
              <p className={`font-medium ${isDarkMode ? 'text-slate-100' : 'text-slate-900'}`}>{t(locale, 'settings_export_json_button')}</p>
              <p className={`mt-1 text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{knotCount} knots · {favoriteEchoCount} favorites</p>
            </button>
            <button onClick={exportPdf} className={`${rowClass} text-left transition-colors hover:border-orange-300`}>
              <ArrowDownTrayIcon className="mb-3 h-5 w-5 text-orange-500" />
              <p className={`font-medium ${isDarkMode ? 'text-slate-100' : 'text-slate-900'}`}>{t(locale, 'settings_export_pdf_button')}</p>
              <p className={`mt-1 text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{t(locale, 'settings_export_body')}</p>
            </button>
          </div>
          <button onClick={onResetAllData} className="mt-4 rounded-2xl border border-red-300/40 px-4 py-2.5 text-red-400 transition-colors hover:bg-red-500/10">
            {t(locale, 'settings_reset_button')}
          </button>
        </section>

        <section className={cardClass}>
          <h2 className={`mb-4 text-xl font-semibold ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>{t(locale, 'settings_section_about')}</h2>
          <div className="space-y-3">
            <div className={rowClass}>
              <p className={`font-medium ${isDarkMode ? 'text-slate-100' : 'text-slate-900'}`}>{t(locale, 'settings_reliability_title')}</p>
              <p className={`mt-1 text-sm leading-7 ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{t(locale, 'settings_reliability_body')}</p>
            </div>
            <div className={rowClass}>
              <p className={`font-medium ${isDarkMode ? 'text-slate-100' : 'text-slate-900'}`}>{t(locale, 'settings_export_title')}</p>
              <p className={`mt-1 text-sm leading-7 ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>{t(locale, 'settings_export_body')}</p>
            </div>
          </div>
        </section>
      </div>
    </div>
  );
};
