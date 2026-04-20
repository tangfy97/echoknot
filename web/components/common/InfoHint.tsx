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
        <>
          <button
            type="button"
            className="fixed inset-0 z-20 md:hidden cursor-default"
            onClick={() => setOpen(false)}
            aria-label={label}
          />
          <span className="fixed z-30 left-4 right-4 bottom-24 md:absolute md:z-20 md:bottom-auto md:top-7 md:left-0 md:right-auto md:w-[18rem] text-xs leading-6 p-3 rounded-2xl bg-white/95 backdrop-blur border border-gray-200 text-gray-600 shadow-sm">
            {text}
          </span>
        </>
      )}
    </span>
  );
};
