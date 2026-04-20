import React from 'react';
import { Locale, t } from '../../i18n';

export const AppFooter: React.FC<{ locale: Locale; isDarkMode: boolean }> = ({ locale, isDarkMode }) => {
  const copyright = t(locale, 'footer_copyright');
  const parts = copyright.split('TangSpark');

  return (
    <footer className="px-6 pb-24 pt-6 md:px-8">
      <div className={`mx-auto max-w-4xl text-center text-xs leading-6 ${isDarkMode ? 'text-slate-500' : 'text-slate-500'}`}>
        <p>
          {parts[0]}
          <a
            href="https://tang-spark.no"
            target="_blank"
            rel="noreferrer"
            className={`underline decoration-transparent transition-colors ${
              isDarkMode ? 'hover:text-orange-300 hover:decoration-orange-400' : 'hover:text-slate-800 hover:decoration-orange-400'
            }`}
          >
            TangSpark
          </a>
          {parts.slice(1).join('TangSpark')}
        </p>
      </div>
    </footer>
  );
};
