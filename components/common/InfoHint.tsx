import React, { useState } from 'react';
import { InformationCircleIcon } from '@heroicons/react/24/outline';

export const InfoHint: React.FC<{ label: string; text: string }> = ({ label, text }) => {
  const [open, setOpen] = useState(false);
  return (
    <span className="relative inline-flex items-center">
      <button
        type="button"
        onClick={() => setOpen((v) => !v)}
        className="inline-flex items-center justify-center w-5 h-5 rounded-full text-gray-500 hover:text-orange-700 hover:bg-orange-50 transition-colors"
        title={label}
      >
        <InformationCircleIcon className="w-4 h-4" />
      </button>
      {open && (
        <span className="absolute z-20 top-7 left-0 md:left-auto md:right-0 w-[min(18rem,calc(100vw-2rem))] text-xs leading-6 p-3 rounded-2xl bg-white/90 backdrop-blur border border-gray-200 text-gray-600 shadow-sm">
          {text}
        </span>
      )}
    </span>
  );
};
