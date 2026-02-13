import React from 'react';
import { Link, useLocation } from 'react-router-dom';
import { PlusIcon, SparklesIcon, Cog6ToothIcon, LinkIcon } from '@heroicons/react/24/outline';
import { Locale, t } from '../../i18n';

export const Navigation: React.FC<{ locale: Locale }> = ({ locale }) => {
  const location = useLocation();
  const isActive = (path: string) => location.pathname === path;

  return (
    <nav className="fixed bottom-0 left-0 right-0 bg-white/70 backdrop-blur-xl border-t border-white/70 px-7 py-3.5 flex justify-between items-center z-50 safe-area-bottom shadow-sm">
      <Link to="/" className={`flex flex-col items-center gap-1 transition-colors ${isActive('/') ? 'text-orange-600' : 'text-gray-400 hover:text-gray-600'}`}>
        <LinkIcon className="w-6 h-6" />
        <span className="text-[10px] font-semibold uppercase tracking-wider">{t(locale, 'nav_knots')}</span>
      </Link>
      <Link to="/echo" className={`flex flex-col items-center gap-1 transition-colors ${isActive('/echo') ? 'text-orange-600' : 'text-gray-400 hover:text-gray-600'}`}>
        <span data-tour="nav-echo" className="hidden" />
        <SparklesIcon className="w-6 h-6" />
        <span className="text-[10px] font-semibold uppercase tracking-wider">{t(locale, 'nav_echo')}</span>
      </Link>
      <Link
        to="/add"
        data-tour="nav-add"
        className="relative -top-7 flex items-center justify-center w-14 h-14 rounded-full text-white shadow-sm border border-orange-300 bg-gradient-to-br from-orange-500 to-amber-500 transition-transform duration-200 hover:scale-105 active:scale-95"
      >
        <PlusIcon className="w-8 h-8" />
      </Link>
      <Link to="/settings" data-tour="nav-settings" className={`flex flex-col items-center gap-1 transition-colors ${isActive('/settings') ? 'text-orange-600' : 'text-gray-400 hover:text-gray-600'}`}>
        <Cog6ToothIcon className="w-6 h-6" />
        <span className="text-[10px] font-semibold uppercase tracking-wider">{t(locale, 'nav_settings')}</span>
      </Link>
    </nav>
  );
};
