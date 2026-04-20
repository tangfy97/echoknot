import React from 'react';
import { Cog6ToothIcon, LinkIcon, PlusIcon, SparklesIcon } from '@heroicons/react/24/outline';
import { Link, useLocation } from 'react-router-dom';
import { Locale, t } from '../../i18n';

export const Navigation: React.FC<{ locale: Locale; isDarkMode: boolean }> = ({ locale, isDarkMode }) => {
  const location = useLocation();
  const isActive = (path: string) => location.pathname === path;
  const shellClass = isDarkMode
    ? 'fixed bottom-0 left-0 right-0 z-50 border-t border-white/10 bg-slate-950/88 backdrop-blur-2xl'
    : 'fixed bottom-0 left-0 right-0 z-50 border-t border-white/70 bg-white/78 backdrop-blur-2xl';

  return (
    <nav className={shellClass}>
      <div className="mx-auto flex max-w-4xl items-end justify-between px-7 py-3.5">
        <Link
          to="/"
          className={`flex flex-col items-center gap-1 transition-colors ${
            isActive('/') ? 'text-orange-500' : isDarkMode ? 'text-slate-500 hover:text-slate-200' : 'text-slate-400 hover:text-slate-700'
          }`}
        >
          <LinkIcon className="h-6 w-6" />
          <span className="text-[10px] font-semibold uppercase tracking-[0.22em]">{t(locale, 'nav_knots')}</span>
        </Link>
        <Link
          to="/echo"
          className={`flex flex-col items-center gap-1 transition-colors ${
            isActive('/echo') ? 'text-orange-500' : isDarkMode ? 'text-slate-500 hover:text-slate-200' : 'text-slate-400 hover:text-slate-700'
          }`}
        >
          <SparklesIcon className="h-6 w-6" />
          <span className="text-[10px] font-semibold uppercase tracking-[0.22em]">{t(locale, 'nav_echo')}</span>
        </Link>
        <Link
          to="/add"
          className="relative -top-7 flex h-16 w-16 items-center justify-center rounded-full border border-orange-300 bg-gradient-to-br from-orange-500 via-amber-500 to-orange-600 text-white shadow-[0_22px_40px_-20px_rgba(234,88,12,0.8)] transition-transform duration-200 hover:scale-105 active:scale-95"
        >
          <PlusIcon className="h-8 w-8" />
        </Link>
        <Link
          to="/settings"
          className={`flex flex-col items-center gap-1 transition-colors ${
            isActive('/settings') ? 'text-orange-500' : isDarkMode ? 'text-slate-500 hover:text-slate-200' : 'text-slate-400 hover:text-slate-700'
          }`}
        >
          <Cog6ToothIcon className="h-6 w-6" />
          <span className="text-[10px] font-semibold uppercase tracking-[0.22em]">{t(locale, 'nav_settings')}</span>
        </Link>
      </div>
    </nav>
  );
};
