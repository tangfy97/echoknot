import React, { useEffect, useState } from 'react';
import { XMarkIcon } from '@heroicons/react/24/outline';
import { useLocation, useNavigate } from 'react-router-dom';
import { Locale, t } from '../../i18n';
import { LEARNING_LANGUAGE_OPTIONS, learningLanguageLabel, proficiencyLabel, renderBrandAwareText } from '../../lib/uiHelpers';
import { AppProficiencyLevel } from '../../types';

export const WalkthroughModal: React.FC<{
  onClose: (goToAdd: boolean) => void;
  locale: Locale;
  currentTargetLanguage: string;
  currentProficiencyLevel: AppProficiencyLevel;
  onSetTargetLanguage: (lang: string) => void;
  onSetProficiencyLevel: (level: AppProficiencyLevel) => void;
  isDarkMode: boolean;
}> = ({
  onClose,
  locale,
  currentTargetLanguage,
  currentProficiencyLevel,
  onSetTargetLanguage,
  onSetProficiencyLevel,
  isDarkMode,
}) => {
  const [step, setStep] = useState(0);
  const [selectedLearningLanguage, setSelectedLearningLanguage] = useState(currentTargetLanguage);
  const [selectedProficiency, setSelectedProficiency] = useState<AppProficiencyLevel>(currentProficiencyLevel);
  const navigate = useNavigate();
  const location = useLocation();

  const steps: Array<{ title: string; body: string; kind?: 'language' | 'proficiency'; route: string }> = [
    {
      title: t(locale, 'walkthrough_title_0'),
      body: t(locale, 'walkthrough_body_0'),
      kind: 'language',
      route: '/settings',
    },
    {
      title: t(locale, 'walkthrough_title_proficiency'),
      body: t(locale, 'walkthrough_body_proficiency'),
      kind: 'proficiency',
      route: '/settings',
    },
    {
      title: t(locale, 'walkthrough_title_1'),
      body: t(locale, 'walkthrough_body_1'),
      route: '/',
    },
    {
      title: t(locale, 'walkthrough_title_2'),
      body: t(locale, 'walkthrough_body_2', { brand: 'Echoknot' }),
      route: '/add',
    },
    {
      title: t(locale, 'walkthrough_title_4'),
      body: t(locale, 'walkthrough_body_4'),
      route: '/echo',
    },
  ];

  const current = steps[step];
  const isLast = step === steps.length - 1;
  const cardClass = isDarkMode
    ? 'w-full max-w-2xl rounded-[2rem] border border-white/10 bg-slate-900/92 p-6 shadow-2xl shadow-black/40 md:p-8'
    : 'w-full max-w-2xl rounded-[2rem] border border-white/80 bg-white/88 p-6 shadow-[0_30px_80px_-36px_rgba(15,23,42,0.35)] md:p-8';

  useEffect(() => {
    if (location.pathname !== current.route) {
      navigate(current.route);
    }
  }, [current.route, location.pathname, navigate]);

  return (
    <div className="fixed inset-0 z-[70] flex items-center justify-center bg-slate-950/45 p-4 backdrop-blur-md">
      <div className={cardClass}>
        <div className="mb-5 flex items-start justify-between gap-3">
          <div>
            <p className={`text-xs font-semibold uppercase tracking-[0.28em] ${isDarkMode ? 'text-slate-400' : 'text-slate-500'}`}>
              {t(locale, 'walkthrough_badge')}
            </p>
            <h3 className={`mt-2 text-3xl font-bold tracking-tight ${isDarkMode ? 'text-slate-50' : 'text-slate-900'}`}>
              {current.title}
            </h3>
          </div>
          <button
            onClick={() => onClose(false)}
            className={`rounded-2xl border p-2 ${isDarkMode ? 'border-white/10 text-slate-400 hover:bg-white/5' : 'border-slate-200 text-slate-500 hover:bg-slate-50'}`}
          >
            <XMarkIcon className="h-5 w-5" />
          </button>
        </div>

        <p className={`max-w-xl text-base leading-8 ${isDarkMode ? 'text-slate-300' : 'text-slate-700'}`}>
          {renderBrandAwareText(current.body)}
        </p>

        {current.kind === 'language' && (
          <div className={`mt-5 rounded-[1.5rem] border p-4 ${isDarkMode ? 'border-white/10 bg-white/5' : 'border-white/70 bg-white/65'}`}>
            <p className={`mb-4 text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-600'}`}>{t(locale, 'walkthrough_pick_language')}</p>
            <div className="grid gap-2 sm:grid-cols-3">
              {LEARNING_LANGUAGE_OPTIONS.map((lang) => (
                <button
                  key={lang}
                  onClick={() => setSelectedLearningLanguage(lang)}
                  className={`rounded-2xl border px-3 py-3 text-sm transition-colors ${
                    selectedLearningLanguage === lang
                      ? 'border-orange-300 bg-orange-500/10 text-orange-500'
                      : isDarkMode
                        ? 'border-white/10 bg-white/5 text-slate-300 hover:bg-white/10'
                        : 'border-slate-200 bg-white/75 text-slate-700 hover:bg-white'
                  }`}
                >
                  {learningLanguageLabel(lang, locale)}
                </button>
              ))}
            </div>
          </div>
        )}

        {current.kind === 'proficiency' && (
          <div className={`mt-5 rounded-[1.5rem] border p-4 ${isDarkMode ? 'border-white/10 bg-white/5' : 'border-white/70 bg-white/65'}`}>
            <p className={`mb-4 text-sm ${isDarkMode ? 'text-slate-400' : 'text-slate-600'}`}>{t(locale, 'walkthrough_pick_proficiency')}</p>
            <div className="grid gap-2">
              {(['beginnerA2', 'intermediateB1B2', 'advancedC1'] as AppProficiencyLevel[]).map((level) => (
                <button
                  key={level}
                  onClick={() => setSelectedProficiency(level)}
                  className={`rounded-2xl border px-4 py-3 text-left transition-colors ${
                    selectedProficiency === level
                      ? 'border-orange-300 bg-orange-500/10'
                      : isDarkMode
                        ? 'border-white/10 bg-white/5 hover:bg-white/10'
                        : 'border-slate-200 bg-white/75 hover:bg-white'
                  }`}
                >
                  <p className={`font-semibold ${selectedProficiency === level ? 'text-orange-500' : isDarkMode ? 'text-slate-100' : 'text-slate-900'}`}>
                    {proficiencyLabel(level)}
                  </p>
                </button>
              ))}
            </div>
          </div>
        )}

        <div className="mt-7 flex items-center justify-between">
          <p className={`text-sm ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>
            {t(locale, 'walkthrough_step_label', { current: step + 1, total: steps.length })}
          </p>
          <div className="flex gap-2">
            {step > 0 && (
              <button
                onClick={() => setStep((value) => value - 1)}
                className={`rounded-2xl border px-4 py-2.5 transition-colors ${isDarkMode ? 'border-white/10 text-slate-300 hover:bg-white/5' : 'border-slate-200 text-slate-700 hover:bg-slate-50'}`}
              >
                {t(locale, 'walkthrough_back')}
              </button>
            )}
            <button
              onClick={() => {
                if (current.kind === 'language') onSetTargetLanguage(selectedLearningLanguage);
                if (current.kind === 'proficiency') onSetProficiencyLevel(selectedProficiency);
                if (isLast) onClose(true);
                else setStep((value) => value + 1);
              }}
              className="rounded-2xl border border-orange-300 bg-gradient-to-r from-orange-500 to-amber-500 px-5 py-2.5 font-semibold text-white transition-transform hover:scale-[1.01]"
            >
              {isLast ? renderBrandAwareText(t(locale, 'walkthrough_start', { brand: 'Echoknot' })) : t(locale, 'walkthrough_next')}
            </button>
          </div>
        </div>
      </div>
    </div>
  );
};
