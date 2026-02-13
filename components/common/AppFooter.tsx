import React from 'react';
import { Locale, t } from '../../i18n';

export const AppFooter: React.FC<{ locale: Locale }> = ({ locale }) => {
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
