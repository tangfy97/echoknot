import React, { useEffect, useMemo } from 'react';
import { HashRouter as Router, Route, Routes } from 'react-router-dom';
import { AppFooter } from './components/common/AppFooter';
import { Navigation } from './components/common/Navigation';
import { WalkthroughModal } from './components/onboarding/WalkthroughModal';
import { useAppController } from './hooks/useAppController';
import { fontScaleFactor } from './lib/uiHelpers';
import { AddWordView } from './views/AddWordView';
import { DashboardView } from './views/DashboardView';
import { DictionaryView } from './views/DictionaryView';
import { EchoView } from './views/EchoView';
import { SettingsView } from './views/SettingsView';

export default function App() {
  const {
    vocab,
    settings,
    recentEchos,
    favoriteEchos,
    locale,
    showWalkthrough,
    remainingDailyAutoFills,
    remainingDailyEchos,
    hasStreakToday,
    updateSettings,
    addWord,
    editWord,
    deleteWord,
    normalizeWordBookCapitalization,
    refreshWordDetails,
    refreshWordBook,
    markAIQuotaExceeded,
    consumeAutoFillCredit,
    consumeEchoCredit,
    closeWalkthrough,
    replayWalkthrough,
    saveGeneratedEcho,
    toggleFavoriteEcho,
    deleteEcho,
    deleteAllEchos,
    resetAllData,
    exportJson,
    exportPdf,
  } = useAppController();

  const prefersDark =
    typeof window !== 'undefined' && window.matchMedia('(prefers-color-scheme: dark)').matches;
  const isDarkMode = settings.themeMode === 'dark' || (settings.themeMode === 'system' && prefersDark);

  const appShellClass = useMemo(
    () =>
      isDarkMode
        ? 'relative min-h-screen overflow-x-hidden bg-[#11161f] text-slate-100 pb-28'
        : 'relative min-h-screen overflow-x-hidden bg-[#f7efe7] text-stone-900 pb-28',
    [isDarkMode]
  );

  useEffect(() => {
    document.documentElement.style.colorScheme = isDarkMode ? 'dark' : 'light';
  }, [isDarkMode]);

  return (
    <Router>
      <div className={appShellClass} style={{ fontSize: `${fontScaleFactor(settings.fontScale) * 100}%` }}>
        <div
          className={`fixed inset-0 -z-10 ${
            isDarkMode
              ? 'bg-[radial-gradient(circle_at_top_left,_rgba(214,145,108,0.18),_transparent_28%),radial-gradient(circle_at_bottom_right,_rgba(112,126,156,0.14),_transparent_26%),linear-gradient(180deg,_#171e2b,_#121720_45%,_#0d121c)]'
              : 'bg-[radial-gradient(circle_at_top_left,_rgba(214,145,108,0.18),_transparent_28%),radial-gradient(circle_at_bottom_right,_rgba(193,164,132,0.18),_transparent_22%),linear-gradient(180deg,_#faf5ef,_#f7efe7_55%,_#efe2d5)]'
          }`}
        />

        <Routes>
          <Route
            path="/"
            element={
              <DashboardView
                vocab={vocab}
                settings={settings}
                hasStreakToday={hasStreakToday}
                onDelete={deleteWord}
                onEdit={editWord}
                onRefreshDetails={refreshWordDetails}
                onReplayWalkthrough={replayWalkthrough}
                locale={locale}
                isDarkMode={isDarkMode}
              />
            }
          />
          <Route
            path="/dictionary"
            element={
              <DictionaryView
                vocab={vocab}
                locale={locale}
                preferredLanguage={settings.targetLanguage}
                onDelete={deleteWord}
                onEdit={editWord}
                onNormalizeWords={normalizeWordBookCapitalization}
                onRefreshWordBook={refreshWordBook}
                onRefreshDetails={refreshWordDetails}
                isDarkMode={isDarkMode}
              />
            }
          />
          <Route
            path="/add"
            element={
              <AddWordView
                onAdd={addWord}
                aiQuotaExceeded={settings.aiQuotaExceeded}
                remainingDailyAutoFills={remainingDailyAutoFills}
                onConsumeAutoFillCredit={consumeAutoFillCredit}
                onQuotaExceeded={markAIQuotaExceeded}
                targetLanguage={settings.targetLanguage}
                proficiencyLevel={settings.proficiencyLevel}
                locale={locale}
                isDarkMode={isDarkMode}
              />
            }
          />
          <Route
            path="/echo"
            element={
              <EchoView
                vocab={vocab}
                aiQuotaExceeded={settings.aiQuotaExceeded}
                remainingDailyEchos={remainingDailyEchos}
                targetLanguage={settings.targetLanguage}
                proficiencyLevel={settings.proficiencyLevel}
                echoSentenceLimit={settings.echoSentenceLimit}
                recentEchos={recentEchos}
                favoriteEchos={favoriteEchos}
                onQuotaExceeded={markAIQuotaExceeded}
                onConsumeEchoCredit={consumeEchoCredit}
                onSaveGeneratedEcho={saveGeneratedEcho}
                onToggleFavoriteEcho={toggleFavoriteEcho}
                onDeleteEcho={deleteEcho}
                onDeleteAllEchos={deleteAllEchos}
                locale={locale}
                isDarkMode={isDarkMode}
              />
            }
          />
          <Route
            path="/settings"
            element={
              <SettingsView
                settings={settings}
                knotCount={vocab.length}
                favoriteEchoCount={favoriteEchos.length}
                remainingDailyAutoFills={remainingDailyAutoFills}
                remainingDailyEchos={remainingDailyEchos}
                onSaveLanguage={(lang) => updateSettings((prev) => ({ ...prev, targetLanguage: lang }))}
                onToggleRecentPreview={(next) => updateSettings((prev) => ({ ...prev, showRecentPreview: next }))}
                onReplayWalkthrough={replayWalkthrough}
                onSaveAppLanguage={(lang) => updateSettings((prev) => ({ ...prev, appLanguage: lang }))}
                onSaveThemeMode={(mode) => updateSettings((prev) => ({ ...prev, themeMode: mode }))}
                onSaveFontScale={(scale) => updateSettings((prev) => ({ ...prev, fontScale: scale }))}
                onSaveProficiencyLevel={(level) => updateSettings((prev) => ({ ...prev, proficiencyLevel: level }))}
                onSaveEchoSentenceLimit={(count) => updateSettings((prev) => ({ ...prev, echoSentenceLimit: count }))}
                onSaveRecentKnotsLimit={(count) => updateSettings((prev) => ({ ...prev, recentKnotsVisibleCount: count }))}
                onSaveAllKnotsCollapsedLimit={(count) => updateSettings((prev) => ({ ...prev, allKnotsCollapsedCount: count }))}
                onExportJson={exportJson}
                onExportPdf={exportPdf}
                onResetAllData={resetAllData}
                locale={locale}
                isDarkMode={isDarkMode}
              />
            }
          />
        </Routes>

        <AppFooter locale={locale} isDarkMode={isDarkMode} />
        <Navigation locale={locale} isDarkMode={isDarkMode} />

        {showWalkthrough && (
          <WalkthroughModal
            onClose={closeWalkthrough}
            locale={locale}
            currentTargetLanguage={settings.targetLanguage}
            currentProficiencyLevel={settings.proficiencyLevel}
            onSetTargetLanguage={(lang) => updateSettings((prev) => ({ ...prev, targetLanguage: lang }))}
            onSetProficiencyLevel={(level) => updateSettings((prev) => ({ ...prev, proficiencyLevel: level }))}
            isDarkMode={isDarkMode}
          />
        )}
      </div>
    </Router>
  );
}
