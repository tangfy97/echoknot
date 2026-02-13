import React from 'react';
import { HashRouter as Router, Routes, Route } from 'react-router-dom';
import { Navigation } from './components/common/Navigation';
import { AppFooter } from './components/common/AppFooter';
import { WalkthroughModal } from './components/onboarding/WalkthroughModal';
import { DashboardView } from './views/DashboardView';
import { AddWordView } from './views/AddWordView';
import { EchoView } from './views/EchoView';
import { SettingsView } from './views/SettingsView';
import { useAppController } from './hooks/useAppController';

export default function App() {
  const {
    vocab,
    settings,
    locale,
    showWalkthrough,
    setSettings,
    addWord,
    deleteWord,
    markAIQuotaExceeded,
    closeWalkthrough,
    replayWalkthrough,
  } = useAppController();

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
              <DashboardView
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
              <AddWordView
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
            element={
              <EchoView
                vocab={vocab}
                aiQuotaExceeded={settings.aiQuotaExceeded}
                onQuotaExceeded={markAIQuotaExceeded}
                targetLanguage={settings.targetLanguage}
                locale={locale}
              />
            }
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

        {showWalkthrough && (
          <WalkthroughModal
            onClose={closeWalkthrough}
            locale={locale}
            currentTargetLanguage={settings.targetLanguage}
            onSetTargetLanguage={(lang) => setSettings((prev) => ({ ...prev, targetLanguage: lang }))}
          />
        )}
      </div>
    </Router>
  );
}
