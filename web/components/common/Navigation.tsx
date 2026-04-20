import React from 'react';
import { BookOpenIcon, Cog6ToothIcon, HomeIcon, PlusIcon, SparklesIcon } from '@heroicons/react/24/outline';
import { Link, useLocation } from 'react-router-dom';
import { Locale, t } from '../../i18n';

export const Navigation: React.FC<{ locale: Locale; isDarkMode: boolean }> = ({ locale, isDarkMode }) => {
  const location = useLocation();
  const isActive = (path: string) => location.pathname === path;

  const shellClass = isDarkMode
    ? 'fixed bottom-4 left-1/2 z-50 w-[min(calc(100%-1.5rem),32rem)] -translate-x-1/2 rounded-full border border-white/10 bg-slate-950/82 px-3 py-2 shadow-[0_24px_60px_-30px_rgba(0,0,0,0.65)] backdrop-blur-2xl'
    : 'fixed bottom-4 left-1/2 z-50 w-[min(calc(100%-1.5rem),32rem)] -translate-x-1/2 rounded-full border border-white/80 bg-white/76 px-3 py-2 shadow-[0_24px_60px_-34px_rgba(15,23,42,0.28)] backdrop-blur-2xl';

  const itemClass = (active: boolean) =>
    `flex min-w-0 flex-1 items-center justify-center gap-2 rounded-full px-3 py-2.5 text-sm transition-colors ${
      active
        ? 'bg-orange-500/12 text-orange-500'
        : isDarkMode
          ? 'text-slate-400 hover:bg-white/5 hover:text-slate-100'
          : 'text-stone-500 hover:bg-stone-100/80 hover:text-stone-900'
    }`;

  return (
    <>
      <Link
        to="/add"
        className="fixed bottom-24 right-4 z-50 flex h-14 w-14 items-center justify-center rounded-full border border-orange-300 bg-gradient-to-br from-orange-500 to-amber-500 text-white shadow-[0_24px_45px_-20px_rgba(234,88,12,0.6)] transition-transform hover:scale-105 md:bottom-6 md:right-6"
        aria-label={t(locale, 'add_title')}
      >
        <PlusIcon className="h-7 w-7" />
      </Link>

      <nav className={shellClass}>
        <div className="flex items-center gap-1">
          <Link to="/" className={itemClass(isActive('/'))}>
            <HomeIcon className="h-5 w-5 shrink-0" />
            <span className="truncate text-xs font-semibold uppercase tracking-[0.16em] sm:text-[11px]">{t(locale, 'nav_home')}</span>
          </Link>
          <Link to="/dictionary" className={itemClass(isActive('/dictionary'))}>
            <BookOpenIcon className="h-5 w-5 shrink-0" />
            <span className="truncate text-xs font-semibold uppercase tracking-[0.16em] sm:text-[11px]">{t(locale, 'nav_knots')}</span>
          </Link>
          <Link to="/echo" className={itemClass(isActive('/echo'))}>
            <SparklesIcon className="h-5 w-5 shrink-0" />
            <span className="truncate text-xs font-semibold uppercase tracking-[0.16em] sm:text-[11px]">{t(locale, 'nav_echo')}</span>
          </Link>
          <Link to="/settings" className={itemClass(isActive('/settings'))}>
            <Cog6ToothIcon className="h-5 w-5 shrink-0" />
            <span className="truncate text-xs font-semibold uppercase tracking-[0.16em] sm:text-[11px]">{t(locale, 'nav_settings')}</span>
          </Link>
        </div>
      </nav>
    </>
  );
};
