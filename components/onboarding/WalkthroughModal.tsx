import React, { useEffect, useState } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import { XMarkIcon } from '@heroicons/react/24/outline';
import { Locale, t } from '../../i18n';
import { LEARNING_LANGUAGE_OPTIONS, learningLanguageLabel, renderBrandAwareText } from '../../lib/uiHelpers';

const glassCard = 'bg-white/55 backdrop-blur-xl border border-white/65 rounded-3xl shadow-sm';

export const WalkthroughModal: React.FC<{
  onClose: (goToAdd: boolean) => void;
  locale: Locale;
  currentTargetLanguage: string;
  onSetTargetLanguage: (lang: string) => void;
}> = ({ onClose, locale, currentTargetLanguage, onSetTargetLanguage }) => {
  const [step, setStep] = useState(0);
  const [selectedLearningLanguage, setSelectedLearningLanguage] = useState(currentTargetLanguage);
  const navigate = useNavigate();
  const location = useLocation();

  const steps: Array<{ title: string; body: string; kind?: 'language'; route: string }> = [
    {
      title: t(locale, 'walkthrough_title_0'),
      body: t(locale, 'walkthrough_body_0'),
      kind: 'language',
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
      title: t(locale, 'walkthrough_title_3'),
      body: t(locale, 'walkthrough_body_3'),
      route: '/',
    },
    {
      title: t(locale, 'walkthrough_title_4'),
      body: t(locale, 'walkthrough_body_4'),
      route: '/echo',
    },
  ];

  const isLast = step === steps.length - 1;
  const current = steps[step];

  useEffect(() => {
    if (location.pathname !== current.route) {
      navigate(current.route);
    }
  }, [current.route, location.pathname, navigate]);

  return (
    <div className="fixed inset-0 z-[60] bg-gray-900/20 backdrop-blur-[1px] flex items-center justify-center p-4">
      <div className={`${glassCard} w-full max-w-xl p-5 md:p-7`}>
        <div className="flex items-start justify-between gap-3 mb-4">
          <div>
            <p className="text-xs uppercase tracking-widest text-gray-500 font-semibold">{t(locale, 'walkthrough_badge')}</p>
            <h3 className="text-2xl font-bold text-gray-900 serif mt-1">{steps[step].title}</h3>
          </div>
          <button onClick={() => onClose(false)} className="p-2 rounded-xl hover:bg-white/70 border border-white/70 text-gray-500">
            <XMarkIcon className="w-5 h-5" />
          </button>
        </div>

        <p className="text-gray-700 leading-8 text-base">{renderBrandAwareText(steps[step].body)}</p>

        {steps[step].kind === 'language' && (
          <div className="mt-4 rounded-2xl border border-white/80 bg-white/60 p-4">
            <p className="text-sm text-gray-600 mb-3">{t(locale, 'walkthrough_pick_language')}</p>
            <div className="grid grid-cols-2 sm:grid-cols-3 gap-2">
              {LEARNING_LANGUAGE_OPTIONS.map((lang) => (
                <button
                  key={lang}
                  onClick={() => setSelectedLearningLanguage(lang)}
                  className={`py-2.5 px-2 rounded-xl text-sm border transition-colors ${
                    selectedLearningLanguage === lang
                      ? 'border-orange-300 bg-orange-50 text-orange-800'
                      : 'border-gray-200 bg-white/80 text-gray-700 hover:bg-white'
                  }`}
                >
                  {learningLanguageLabel(lang, locale)}
                </button>
              ))}
            </div>
          </div>
        )}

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
                if (steps[step].kind === 'language') {
                  onSetTargetLanguage(selectedLearningLanguage);
                }
                if (isLast) onClose(true);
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
