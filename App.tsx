import React, { useState, useEffect } from 'react';
import { HashRouter as Router, Routes, Route, Link, useNavigate, useLocation } from 'react-router-dom';
import { PlusIcon, BookOpenIcon, SparklesIcon, Cog6ToothIcon, ChevronLeftIcon, TrashIcon, BoltIcon } from '@heroicons/react/24/outline';
import { WordEntry } from './types';
import { expandWord, generateEchoStory, autoFillWord, isQuotaExceededError } from './services/geminiService';

const Navigation: React.FC = () => {
  const location = useLocation();
  const isActive = (path: string) => location.pathname === path;

  return (
    <nav className="fixed bottom-0 left-0 right-0 bg-white/95 backdrop-blur border-t border-gray-200 px-7 py-3.5 flex justify-between items-center z-50 safe-area-bottom shadow-sm">
      <Link to="/" className={`flex flex-col items-center gap-1 transition-colors ${isActive('/') ? 'text-orange-600' : 'text-gray-400 hover:text-gray-600'}`}>
        <BookOpenIcon className="w-6 h-6" />
        <span className="text-[10px] font-semibold uppercase tracking-wider">Knots</span>
      </Link>
      <Link to="/echo" className={`flex flex-col items-center gap-1 transition-colors ${isActive('/echo') ? 'text-orange-600' : 'text-gray-400 hover:text-gray-600'}`}>
        <SparklesIcon className="w-6 h-6" />
        <span className="text-[10px] font-semibold uppercase tracking-wider">Echo</span>
      </Link>
      <Link
        to="/add"
        className="relative -top-7 flex items-center justify-center w-14 h-14 rounded-full text-white shadow-sm border border-orange-300 bg-gradient-to-br from-orange-500 to-amber-500 transition-transform duration-200 hover:scale-105 active:scale-95"
      >
        <PlusIcon className="w-8 h-8" />
      </Link>
      <Link to="/settings" className={`flex flex-col items-center gap-1 transition-colors ${isActive('/settings') ? 'text-orange-600' : 'text-gray-400 hover:text-gray-600'}`}>
        <Cog6ToothIcon className="w-6 h-6" />
        <span className="text-[10px] font-semibold uppercase tracking-wider">Set</span>
      </Link>
    </nav>
  );
};

const Dashboard: React.FC<{ vocab: WordEntry[]; onDelete: (id: string) => void }> = ({ vocab, onDelete }) => {
  return (
    <div className="pb-28 pt-10 px-6 md:px-8 max-w-3xl mx-auto">
      <header className="mb-9">
        <h1 className="text-4xl md:text-5xl font-bold text-gray-900 serif tracking-tight">My Knots</h1>
        <p className="text-gray-500 text-sm md:text-base mt-2 leading-7">You have captured {vocab.length} knots of language.</p>
      </header>

      {vocab.length === 0 ? (
        <div className="flex flex-col items-center justify-center py-20 text-center bg-white border border-gray-200 rounded-3xl shadow-sm px-8">
          <div className="w-20 h-20 bg-gray-100 rounded-full flex items-center justify-center mb-5">
            <BookOpenIcon className="w-10 h-10 text-gray-400" />
          </div>
          <p className="text-lg text-gray-700 leading-8">No words tied yet. Tap the plus button to begin.</p>
        </div>
      ) : (
        <div className="space-y-5">
          {vocab
            .sort((a, b) => b.createdAt - a.createdAt)
            .map((entry) => (
              <div key={entry.id} className="bg-white rounded-3xl p-6 shadow-sm border border-gray-200">
                <div className="flex justify-between items-start gap-4">
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-2 mb-1.5">
                      <h3 className="text-2xl font-semibold text-gray-900 tracking-tight">{entry.word}</h3>
                      <span className="text-[10px] font-semibold text-orange-700 uppercase px-2 py-1 bg-orange-50 rounded-full border border-orange-100">
                        {entry.language}
                      </span>
                    </div>
                    <p className="text-orange-700 font-semibold text-lg leading-7">{entry.translation}</p>
                  </div>
                  <button
                    onClick={() => onDelete(entry.id)}
                    className="p-2 rounded-full text-gray-400 hover:text-red-500 hover:bg-red-50 transition-colors"
                    title="Delete word"
                  >
                    <TrashIcon className="w-5 h-5" />
                  </button>
                </div>

                {(entry.sampleUsage || entry.sampleUsageTranslation) && (
                  <div className="mt-5 p-5 bg-gray-50 rounded-2xl border border-gray-200">
                    <p className="text-[11px] font-semibold text-gray-500 uppercase tracking-widest mb-2">Usage</p>
                    <p className="text-gray-800 font-medium mb-1.5 leading-8">{entry.sampleUsage}</p>
                    {entry.sampleUsageTranslation && (
                      <p className="text-gray-500 text-sm leading-7">{entry.sampleUsageTranslation}</p>
                    )}
                  </div>
                )}

                {entry.context && (
                  <div className="mt-4 text-sm text-gray-500 leading-7 px-1">Memory: {entry.context}</div>
                )}

                {entry.aiExpansion && entry.aiExpansion.synonyms.length > 0 && (
                  <div className="mt-5 pt-5 border-t border-gray-100">
                    <p className="text-[11px] font-semibold text-gray-500 uppercase tracking-widest mb-2">Synonyms</p>
                    <div className="flex flex-wrap gap-2">
                      {entry.aiExpansion.synonyms.slice(0, 6).map((s) => (
                        <span key={s} className="text-xs bg-white border border-gray-200 text-gray-600 px-2.5 py-1 rounded-full font-medium">
                          {s}
                        </span>
                      ))}
                    </div>
                  </div>
                )}
              </div>
            ))}
        </div>
      )}
    </div>
  );
};

const AddWord: React.FC<{
  onAdd: (entry: Omit<WordEntry, 'id' | 'createdAt'>) => void;
  aiQuotaExceeded: boolean;
  onQuotaExceeded: () => void;
}> = ({ onAdd, aiQuotaExceeded, onQuotaExceeded }) => {
  const [word, setWord] = useState('');
  const [translation, setTranslation] = useState('');
  const [sampleUsage, setSampleUsage] = useState('');
  const [sampleUsageTranslation, setSampleUsageTranslation] = useState('');
  const [context, setContext] = useState('');
  const [isAutoFilling, setIsAutoFilling] = useState(false);
  const [language] = useState(localStorage.getItem('echoknot_lang') || 'Dutch');
  const navigate = useNavigate();

  const handleAutoFill = async () => {
    if (!word || aiQuotaExceeded) return;
    setIsAutoFilling(true);
    try {
      const result = await autoFillWord(word, language);
      setTranslation(result.translation);
      setSampleUsage(result.sampleUsage);
      setSampleUsageTranslation(result.sampleUsageTranslation);
    } catch (err) {
      if (isQuotaExceededError(err)) {
        onQuotaExceeded();
      }
      const message = err instanceof Error ? err.message : 'Unknown error';
      alert(`Auto-fill failed: ${message}`);
    } finally {
      setIsAutoFilling(false);
    }
  };

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!word || (!translation && !isAutoFilling)) return;
    onAdd({
      word,
      translation: translation || '...',
      sampleUsage,
      sampleUsageTranslation,
      context,
      language,
      tags: [],
    });
    navigate('/');
  };

  return (
    <div className="px-6 md:px-8 pt-10 pb-32 max-w-3xl mx-auto">
      <div className="flex items-center gap-4 mb-9">
        <button onClick={() => navigate(-1)} className="p-2 -ml-2 text-gray-600 hover:bg-white border border-transparent hover:border-gray-200 rounded-full transition-colors">
          <ChevronLeftIcon className="w-6 h-6" />
        </button>
        <h1 className="text-4xl font-bold text-gray-900 serif tracking-tight">Tie A Knot</h1>
      </div>

      <form onSubmit={handleSubmit} className="space-y-7">
        <div className="bg-white border border-gray-200 rounded-3xl p-6 shadow-sm">
          <label className="block text-xs font-semibold text-gray-500 uppercase tracking-widest mb-3">The Word</label>
          <div className="relative">
            <input
              autoFocus
              className="w-full bg-white border border-gray-200 rounded-2xl px-5 py-4 text-2xl font-semibold text-gray-900 focus:border-orange-400 outline-none transition-colors pr-16"
              placeholder={`What did you hear in ${language}?`}
              value={word}
              onChange={(e) => setWord(e.target.value)}
            />
            {word && (
              <button
                type="button"
                onClick={handleAutoFill}
                disabled={isAutoFilling || aiQuotaExceeded}
                title={aiQuotaExceeded ? 'Disabled because Gemini quota was reached' : 'Auto-fill with AI'}
                className={`absolute right-2.5 top-1/2 -translate-y-1/2 w-11 h-11 flex items-center justify-center rounded-xl text-white border transition-all ${
                  isAutoFilling || aiQuotaExceeded
                    ? 'bg-gray-400 border-gray-400 opacity-60 cursor-not-allowed'
                    : 'bg-orange-500 border-orange-400 hover:bg-orange-600 hover:scale-105 active:scale-95'
                }`}
              >
                <BoltIcon className="w-5 h-5" />
              </button>
            )}
          </div>
          <p className="mt-3 text-sm text-gray-500 leading-7">AI auto-fill uses Gemini. Free quota can run out and paid usage may apply.</p>
          {aiQuotaExceeded && <p className="mt-1 text-sm font-semibold text-orange-700">AI actions are disabled because quota was reached.</p>}
        </div>

        <div className="bg-white border border-gray-200 rounded-3xl p-6 shadow-sm space-y-6">
          <div>
            <label className="block text-xs font-semibold text-gray-500 uppercase tracking-widest mb-3">Meaning (English)</label>
            <input
              className="w-full bg-white border border-gray-200 rounded-2xl px-5 py-4 text-xl font-medium text-gray-900 focus:border-orange-400 outline-none transition-colors"
              placeholder="Auto-fills after clicking the bolt"
              value={translation}
              onChange={(e) => setTranslation(e.target.value)}
            />
          </div>

          <div>
            <label className="block text-xs font-semibold text-gray-500 uppercase tracking-widest mb-3">Sample Sentence</label>
            <div className="space-y-3">
              <textarea
                className="w-full bg-white border border-gray-200 rounded-2xl px-5 py-4 text-lg font-medium text-gray-800 leading-8 focus:border-orange-400 outline-none transition-colors min-h-[90px]"
                placeholder="The sentence in target language"
                value={sampleUsage}
                onChange={(e) => setSampleUsage(e.target.value)}
              />
              <textarea
                className="w-full bg-gray-50 border border-gray-200 rounded-2xl px-5 py-4 text-base font-medium text-gray-600 leading-7 focus:bg-white focus:border-orange-300 outline-none transition-colors min-h-[75px]"
                placeholder="English translation of usage"
                value={sampleUsageTranslation}
                onChange={(e) => setSampleUsageTranslation(e.target.value)}
              />
            </div>
          </div>
        </div>

        <div className="bg-white border border-gray-200 rounded-3xl p-6 shadow-sm">
          <label className="block text-xs font-semibold text-gray-500 uppercase tracking-widest mb-3">Memory Anchor</label>
          <textarea
            className="w-full bg-white border border-gray-200 rounded-2xl px-5 py-4 text-base text-gray-800 leading-7 focus:border-orange-400 outline-none transition-colors min-h-[95px]"
            placeholder="Where were you and what was happening?"
            value={context}
            onChange={(e) => setContext(e.target.value)}
          />
        </div>

        <button
          type="submit"
          disabled={!word || (!translation && !isAutoFilling)}
          className="w-full bg-orange-500 hover:bg-orange-600 text-white py-5 rounded-2xl font-semibold text-lg shadow-sm border border-orange-400 transition-all duration-200 hover:shadow disabled:bg-gray-300 disabled:border-gray-300 disabled:text-gray-500 disabled:cursor-not-allowed"
        >
          Capture This Knot
        </button>
      </form>
    </div>
  );
};

const EchoView: React.FC<{
  vocab: WordEntry[];
  aiQuotaExceeded: boolean;
  onQuotaExceeded: () => void;
}> = ({ vocab, aiQuotaExceeded, onQuotaExceeded }) => {
  const [story, setStory] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);
  const targetLang = localStorage.getItem('echoknot_lang') || 'Dutch';

  const generateStory = async () => {
    if (vocab.length < 3 || aiQuotaExceeded) return;
    setLoading(true);
    const selected = [...vocab].sort(() => 0.5 - Math.random()).slice(0, 5);
    try {
      const res = await generateEchoStory(selected, targetLang);
      setStory(res);
    } catch (e) {
      if (isQuotaExceededError(e)) {
        onQuotaExceeded();
        setStory('Story generation disabled because Gemini quota was reached.');
      } else {
        setStory('Failed to generate story. Please try again.');
      }
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="px-6 md:px-8 pt-10 pb-28 max-w-3xl mx-auto">
      <header className="mb-9">
        <h1 className="text-4xl md:text-5xl font-bold text-gray-900 serif tracking-tight">Echo Chamber</h1>
        <p className="text-gray-500 text-sm md:text-base mt-2 leading-7">AI weaves your knots into natural reading practice.</p>
      </header>

      {vocab.length < 3 ? (
        <div className="p-10 bg-white border border-gray-200 rounded-3xl text-center shadow-sm">
          <SparklesIcon className="w-14 h-14 text-gray-400 mx-auto mb-5" />
          <p className="text-gray-800 font-semibold text-lg mb-2">Almost ready</p>
          <p className="text-gray-500 text-sm leading-7">Capture {3 - vocab.length} more words to unlock the Echo Chamber.</p>
        </div>
      ) : (
        <div className="space-y-5">
          {!story && !loading && (
            <div className="p-8 border border-gray-200 rounded-3xl text-center bg-white shadow-sm">
              <button
                onClick={generateStory}
                disabled={aiQuotaExceeded}
                className={`px-9 py-4 rounded-2xl font-semibold text-base shadow-sm border transition-all duration-200 ${
                  aiQuotaExceeded
                    ? 'bg-gray-300 border-gray-300 text-gray-500 cursor-not-allowed'
                    : 'bg-orange-500 border-orange-400 text-white hover:bg-orange-600 hover:shadow'
                }`}
              >
                {aiQuotaExceeded ? 'Quota Reached' : 'Start Weaving'}
              </button>
              {aiQuotaExceeded && <p className="mt-3 text-sm text-orange-700 font-semibold">AI actions are disabled until quota resets.</p>}
            </div>
          )}

          {loading && (
            <div className="p-12 flex flex-col items-center justify-center bg-white border border-gray-200 rounded-3xl shadow-sm">
              <div className="relative w-16 h-16 mb-5">
                <div className="absolute inset-0 border-2 border-gray-200 rounded-full" />
                <div className="absolute inset-0 border-2 border-t-orange-500 rounded-full animate-spin" />
              </div>
              <p className="text-gray-500 text-sm uppercase tracking-widest">Weaving your story</p>
            </div>
          )}

          {story && !loading && (
            <div className="bg-white p-8 rounded-3xl shadow-sm border border-gray-200">
              <p className="text-lg leading-8 text-gray-800 whitespace-pre-wrap">{story}</p>
              <div className="mt-8 pt-6 border-t border-gray-100 flex justify-center">
                <button
                  onClick={generateStory}
                  disabled={aiQuotaExceeded}
                  className={`px-7 py-3 rounded-full text-sm font-semibold uppercase tracking-widest border transition-all duration-200 ${
                    aiQuotaExceeded
                      ? 'bg-gray-300 border-gray-300 text-gray-500 cursor-not-allowed'
                      : 'bg-gray-900 border-gray-900 text-white hover:bg-orange-600 hover:border-orange-600'
                  }`}
                >
                  Weave New Story
                </button>
              </div>
            </div>
          )}
        </div>
      )}
    </div>
  );
};

const SettingsView: React.FC<{ aiQuotaExceeded: boolean }> = ({ aiQuotaExceeded }) => {
  const [lang, setLang] = useState(localStorage.getItem('echoknot_lang') || 'Dutch');

  const save = (val: string) => {
    setLang(val);
    localStorage.setItem('echoknot_lang', val);
  };

  return (
    <div className="px-6 md:px-8 pt-10 pb-32 max-w-3xl mx-auto">
      <h1 className="text-4xl md:text-5xl font-bold text-gray-900 serif mb-9 tracking-tight">Set Course</h1>

      <div className="space-y-6">
        <section className="bg-white border border-gray-200 rounded-3xl p-6 shadow-sm">
          <label className="block text-xs font-semibold text-gray-500 uppercase tracking-widest mb-4">Learning Direction</label>
          <div className="grid grid-cols-2 gap-3">
            {['Dutch', 'Spanish', 'French', 'German', 'Japanese', 'Korean', 'Italian', 'Portuguese'].map((l) => (
              <button
                key={l}
                onClick={() => save(l)}
                className={`py-4 rounded-2xl border text-sm font-semibold tracking-wide transition-colors ${
                  lang === l
                    ? 'border-orange-300 bg-orange-50 text-orange-800'
                    : 'border-gray-200 bg-white text-gray-600 hover:border-gray-300 hover:bg-gray-50'
                }`}
              >
                {l}
              </button>
            ))}
          </div>
        </section>

        <section className="p-6 bg-gray-900 rounded-3xl text-white border border-gray-800 shadow-sm">
          <h3 className="font-semibold text-2xl mb-2 tracking-tight">Knot Ledger</h3>
          <p className="text-gray-300 text-sm leading-7">
            Every word you capture is stored locally. Your notes remain available offline, while AI features are used only when connected.
          </p>
        </section>

        <section className="p-6 bg-orange-50 border border-orange-100 rounded-3xl shadow-sm">
          <h3 className="font-semibold text-orange-900 text-lg mb-2">AI Cost Warning</h3>
          <p className="text-sm text-orange-900/90 leading-7">
            Auto-fill and story generation use Gemini API. Free-tier limits can be exhausted, and paid billing may apply depending on your Google AI account settings.
          </p>
          {aiQuotaExceeded && (
            <p className="mt-3 text-sm font-semibold text-orange-800">Quota is currently exhausted. AI buttons are disabled until quota resets or billing is enabled.</p>
          )}
        </section>
      </div>
    </div>
  );
};

export default function App() {
  const [vocab, setVocab] = useState<WordEntry[]>([]);
  const [initialized, setInitialized] = useState(false);
  const [aiQuotaExceeded, setAiQuotaExceeded] = useState(localStorage.getItem('echoknot_ai_quota_exceeded') === '1');

  useEffect(() => {
    const saved = localStorage.getItem('echoknot_vocab');
    if (saved) {
      try {
        setVocab(JSON.parse(saved));
      } catch (e) {
        console.error('Failed to parse vocab', e);
      }
    }
    setInitialized(true);
  }, []);

  useEffect(() => {
    if (initialized) {
      localStorage.setItem('echoknot_vocab', JSON.stringify(vocab));
    }
  }, [vocab, initialized]);

  const markAIQuotaExceeded = () => {
    setAiQuotaExceeded(true);
    localStorage.setItem('echoknot_ai_quota_exceeded', '1');
  };

  const addWord = async (entry: Omit<WordEntry, 'id' | 'createdAt'>) => {
    const newEntry: WordEntry = {
      ...entry,
      id: crypto.randomUUID(),
      createdAt: Date.now(),
    };

    setVocab((prev) => [newEntry, ...prev]);

    try {
      const expansion = await expandWord(newEntry.word, newEntry.language);
      setVocab((prev) => prev.map((v) => (v.id === newEntry.id ? { ...v, aiExpansion: expansion } : v)));
    } catch (err) {
      if (isQuotaExceededError(err)) {
        markAIQuotaExceeded();
      }
      console.error('Linguistic expansion failed', err);
    }
  };

  const deleteWord = (id: string) => {
    if (window.confirm('Untie this knot forever?')) {
      setVocab((prev) => prev.filter((v) => v.id !== id));
    }
  };

  return (
    <Router>
      <div className="min-h-screen bg-gray-100 text-gray-900 pb-20 overflow-x-hidden">
        <Routes>
          <Route path="/" element={<Dashboard vocab={vocab} onDelete={deleteWord} />} />
          <Route path="/add" element={<AddWord onAdd={addWord} aiQuotaExceeded={aiQuotaExceeded} onQuotaExceeded={markAIQuotaExceeded} />} />
          <Route path="/echo" element={<EchoView vocab={vocab} aiQuotaExceeded={aiQuotaExceeded} onQuotaExceeded={markAIQuotaExceeded} />} />
          <Route path="/settings" element={<SettingsView aiQuotaExceeded={aiQuotaExceeded} />} />
        </Routes>
        <Navigation />
      </div>
    </Router>
  );
}
