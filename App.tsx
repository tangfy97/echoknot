
import React, { useState, useEffect } from 'react';
import { HashRouter as Router, Routes, Route, Link, useNavigate, useLocation } from 'react-router-dom';
import { PlusIcon, BookOpenIcon, SparklesIcon, Cog6ToothIcon, ChevronLeftIcon, TrashIcon, BoltIcon } from '@heroicons/react/24/outline';
import { WordEntry } from './types';
import { expandWord, generateEchoStory, autoFillWord, isQuotaExceededError } from './services/geminiService';

// --- Sub-components ---

const Navigation: React.FC = () => {
  const location = useLocation();
  const isActive = (path: string) => location.pathname === path;

  return (
    <nav className="fixed bottom-0 left-0 right-0 bg-white border-t border-slate-200 px-6 py-3 flex justify-between items-center z-50 safe-area-bottom">
      <Link to="/" className={`flex flex-col items-center gap-1 ${isActive('/') ? 'text-indigo-600' : 'text-slate-400'}`}>
        <BookOpenIcon className="w-6 h-6" />
        <span className="text-[10px] font-medium uppercase tracking-wider">Knots</span>
      </Link>
      <Link to="/echo" className={`flex flex-col items-center gap-1 ${isActive('/echo') ? 'text-indigo-600' : 'text-slate-400'}`}>
        <SparklesIcon className="w-6 h-6" />
        <span className="text-[10px] font-medium uppercase tracking-wider">Echo</span>
      </Link>
      <Link to="/add" className="relative -top-8 flex items-center justify-center w-14 h-14 knot-gradient rounded-full text-white shadow-lg shadow-indigo-200 active:scale-95 transition-transform">
        <PlusIcon className="w-8 h-8" />
      </Link>
      <Link to="/settings" className={`flex flex-col items-center gap-1 ${isActive('/settings') ? 'text-indigo-600' : 'text-slate-400'}`}>
        <Cog6ToothIcon className="w-6 h-6" />
        <span className="text-[10px] font-medium uppercase tracking-wider">Set</span>
      </Link>
    </nav>
  );
};

const Dashboard: React.FC<{ vocab: WordEntry[], onDelete: (id: string) => void }> = ({ vocab, onDelete }) => {
  return (
    <div className="pb-24 pt-8 px-6">
      <header className="mb-8">
        <h1 className="text-4xl font-bold text-slate-900 serif">My Knots</h1>
        <p className="text-slate-500 mt-1">You've captured {vocab.length} knots of language.</p>
      </header>

      {vocab.length === 0 ? (
        <div className="flex flex-col items-center justify-center py-20 text-center opacity-40">
          <div className="w-20 h-20 bg-slate-200 rounded-full flex items-center justify-center mb-4">
            <BookOpenIcon className="w-10 h-10" />
          </div>
          <p className="text-lg">No words tied yet.<br/>Tap '+' to begin.</p>
        </div>
      ) : (
        <div className="space-y-4">
          {vocab.sort((a,b) => b.createdAt - a.createdAt).map(entry => (
            <div key={entry.id} className="bg-white rounded-2xl p-5 shadow-sm border border-slate-100 relative group animate-in fade-in slide-in-from-bottom-2 duration-500">
              <div className="flex justify-between items-start">
                <div className="flex-1">
                  <div className="flex items-center gap-2">
                    <h3 className="text-2xl font-bold text-slate-800 tracking-tight">{entry.word}</h3>
                    <span className="text-[10px] font-black text-indigo-300 uppercase px-1.5 py-0.5 bg-indigo-50 rounded">
                      {entry.language}
                    </span>
                  </div>
                  <p className="text-indigo-600 font-bold text-lg">{entry.translation}</p>
                </div>
                <button 
                  onClick={() => onDelete(entry.id)}
                  className="p-2 text-slate-300 hover:text-red-500 transition-colors"
                >
                  <TrashIcon className="w-5 h-5" />
                </button>
              </div>
              
              {(entry.sampleUsage || entry.sampleUsageTranslation) && (
                <div className="mt-4 p-4 bg-slate-50 rounded-2xl border-l-4 border-slate-200">
                  <p className="text-[10px] font-black text-slate-400 uppercase tracking-[0.2em] mb-2">Usage</p>
                  <p className="text-slate-800 font-medium italic mb-1 leading-relaxed">"{entry.sampleUsage}"</p>
                  {entry.sampleUsageTranslation && (
                    <p className="text-slate-500 text-sm">{entry.sampleUsageTranslation}</p>
                  )}
                </div>
              )}

              {entry.context && (
                <div className="mt-3 flex items-start gap-2 text-sm text-slate-400 italic px-1">
                  <span className="text-indigo-300 font-bold">#</span>
                  <span>{entry.context}</span>
                </div>
              )}

              {entry.aiExpansion && (
                <div className="mt-4 pt-4 border-t border-slate-50 space-y-3">
                  <div>
                    <p className="text-[10px] font-bold text-indigo-300 uppercase tracking-widest mb-1">Synonyms</p>
                    <div className="flex flex-wrap gap-1.5">
                      {entry.aiExpansion.synonyms.slice(0, 4).map(s => (
                        <span key={s} className="text-[11px] bg-white border border-slate-100 text-slate-500 px-2 py-0.5 rounded-full font-semibold">{s}</span>
                      ))}
                    </div>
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
  const [language, setLanguage] = useState(localStorage.getItem('echoknot_lang') || 'Dutch');
  const navigate = useNavigate();

  const handleAutoFill = async () => {
    if (!word) return;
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
      const message = err instanceof Error ? err.message : "Unknown error";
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
      tags: [] 
    });
    navigate('/');
  };

  return (
    <div className="px-6 pt-8 pb-32 max-w-2xl mx-auto">
      <div className="flex items-center gap-4 mb-10">
        <button onClick={() => navigate(-1)} className="p-2 -ml-2 text-slate-600 hover:bg-white rounded-full transition-colors">
          <ChevronLeftIcon className="w-6 h-6" />
        </button>
        <h1 className="text-3xl font-bold text-slate-900 serif">Tie a knot</h1>
      </div>

      <form onSubmit={handleSubmit} className="space-y-8">
        <div>
          <label className="block text-xs font-black text-slate-400 uppercase tracking-[0.2em] mb-3 ml-1">The Word</label>
          <div className="relative group">
            <input 
              autoFocus
              className="w-full bg-white border-2 border-slate-100 rounded-3xl px-6 py-5 text-2xl font-bold text-slate-800 focus:border-indigo-500 outline-none transition-all shadow-sm pr-16"
              placeholder={`What did you hear in ${language}?`}
              value={word}
              onChange={(e) => setWord(e.target.value)}
            />
            {word && (
              <button 
                type="button"
                onClick={handleAutoFill}
                disabled={isAutoFilling || aiQuotaExceeded}
                title={aiQuotaExceeded ? "Disabled because Gemini quota was reached" : "Auto-fill with AI magic"}
                className={`absolute right-3 top-1/2 -translate-y-1/2 w-12 h-12 flex items-center justify-center rounded-2xl bg-indigo-600 text-white shadow-lg shadow-indigo-100 transition-all ${(isAutoFilling || aiQuotaExceeded) ? 'opacity-50 cursor-not-allowed' : 'hover:scale-110 active:scale-95'}`}
              >
                <BoltIcon className="w-6 h-6" />
              </button>
            )}
          </div>
          <p className="mt-2 ml-1 text-xs text-slate-400">
            AI auto-fill uses Gemini and may incur costs after free-tier quota.
          </p>
          {aiQuotaExceeded && (
            <p className="mt-1 ml-1 text-xs font-semibold text-amber-600">
              AI actions are disabled because quota was reached.
            </p>
          )}
        </div>

        <div className={`space-y-8 transition-all duration-500 ${!translation && !isAutoFilling ? 'opacity-30 blur-[2px] pointer-events-none' : 'opacity-100 blur-0'}`}>
          <div>
            <label className="block text-xs font-black text-slate-400 uppercase tracking-[0.2em] mb-3 ml-1">Meaning (English)</label>
            <input 
              className="w-full bg-white border-2 border-slate-100 rounded-2xl px-6 py-4 text-xl font-medium text-indigo-600 focus:border-indigo-500 outline-none shadow-sm"
              placeholder="Auto-fills after clicking magic bolt..."
              value={translation}
              onChange={(e) => setTranslation(e.target.value)}
            />
          </div>

          <div>
            <label className="block text-xs font-black text-slate-400 uppercase tracking-[0.2em] mb-3 ml-1">Sample Sentence</label>
            <div className="space-y-3">
              <textarea 
                className="w-full bg-white border-2 border-slate-100 rounded-2xl px-6 py-4 text-lg font-medium text-slate-700 focus:border-indigo-500 outline-none shadow-sm min-h-[80px]"
                placeholder="The sentence in target language..."
                value={sampleUsage}
                onChange={(e) => setSampleUsage(e.target.value)}
              />
              <textarea 
                className="w-full bg-slate-50 border-2 border-transparent rounded-2xl px-6 py-4 text-base font-medium text-slate-500 focus:bg-white focus:border-indigo-200 outline-none min-h-[60px]"
                placeholder="English translation of usage..."
                value={sampleUsageTranslation}
                onChange={(e) => setSampleUsageTranslation(e.target.value)}
              />
            </div>
          </div>
        </div>

        <div>
          <label className="block text-xs font-black text-slate-400 uppercase tracking-[0.2em] mb-3 ml-1">Memory Anchor</label>
          <textarea 
            className="w-full bg-white border-2 border-slate-100 rounded-2xl px-6 py-4 text-base focus:border-indigo-500 outline-none shadow-sm min-h-[80px]"
            placeholder="Where were you? What was happening? (e.g. overheard at the train station)"
            value={context}
            onChange={(e) => setContext(e.target.value)}
          />
        </div>

        <button 
          type="submit"
          disabled={!word || (!translation && !isAutoFilling)}
          className="w-full knot-gradient text-white py-6 rounded-3xl font-black text-xl shadow-xl shadow-indigo-100 active:scale-[0.98] transition-all disabled:grayscale disabled:opacity-20 disabled:scale-100 uppercase tracking-widest"
        >
          Capture this knot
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
    if (vocab.length < 3) return;
    setLoading(true);
    const selected = [...vocab].sort(() => 0.5 - Math.random()).slice(0, 5);
    try {
      const res = await generateEchoStory(selected, targetLang);
      setStory(res);
    } catch (e) {
      if (isQuotaExceededError(e)) {
        onQuotaExceeded();
        setStory("Story generation disabled because Gemini quota was reached.");
      } else {
        setStory("Failed to generate story. Please try again.");
      }
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="px-6 pt-8 pb-24">
      <header className="mb-8">
        <h1 className="text-4xl font-bold text-slate-900 serif">Echo Chamber</h1>
        <p className="text-slate-500 mt-1">AI weaves your knots into immersive stories.</p>
      </header>

      {vocab.length < 3 ? (
        <div className="p-12 bg-white border border-slate-100 rounded-[2.5rem] text-center shadow-sm">
          <SparklesIcon className="w-16 h-16 text-indigo-200 mx-auto mb-6" />
          <p className="text-slate-600 font-bold text-lg mb-2">Almost ready...</p>
          <p className="text-slate-400">Capture {3 - vocab.length} more words to unlock the Echo Chamber.</p>
        </div>
      ) : (
        <div className="space-y-6">
          {!story && !loading && (
            <div className="p-10 border-4 border-dashed border-indigo-50 rounded-[2.5rem] text-center bg-indigo-50/20">
              <button 
                onClick={generateStory}
                disabled={aiQuotaExceeded}
                className={`bg-indigo-600 text-white px-10 py-5 rounded-[2rem] font-black text-lg shadow-xl shadow-indigo-100 uppercase tracking-widest ${aiQuotaExceeded ? 'opacity-50 cursor-not-allowed' : 'active:scale-95 transition-all'}`}
              >
                {aiQuotaExceeded ? 'Quota Reached' : 'Start Weaving'}
              </button>
            </div>
          )}

          {loading && (
            <div className="p-16 flex flex-col items-center justify-center">
              <div className="relative w-24 h-24 mb-6">
                <div className="absolute inset-0 border-4 border-indigo-100 rounded-full"></div>
                <div className="absolute inset-0 border-4 border-t-indigo-600 rounded-full animate-spin"></div>
              </div>
              <p className="text-indigo-600 font-black animate-pulse tracking-widest uppercase text-sm">Tying the knots...</p>
            </div>
          )}

          {story && !loading && (
            <div className="bg-white p-10 rounded-[2.5rem] shadow-sm border border-slate-100 animate-in zoom-in-95 duration-1000">
              <div className="prose prose-indigo max-w-none">
                <p className="text-xl leading-relaxed text-slate-800 whitespace-pre-wrap font-medium serif italic decoration-indigo-100 decoration-4">
                  {story}
                </p>
              </div>
              <div className="mt-10 pt-8 border-t border-slate-50 flex justify-center">
                <button 
                  onClick={generateStory}
                  disabled={aiQuotaExceeded}
                  className={`bg-slate-900 text-white px-8 py-4 rounded-full text-xs font-black uppercase tracking-[0.3em] flex items-center gap-3 ${aiQuotaExceeded ? 'opacity-50 cursor-not-allowed' : 'hover:bg-indigo-600 transition-colors'}`}
                >
                  <SparklesIcon className="w-4 h-4" />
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
    <div className="px-6 pt-8 pb-32">
      <h1 className="text-4xl font-bold text-slate-900 serif mb-10">Set Course</h1>
      
      <div className="space-y-10">
        <section>
          <label className="block text-xs font-black text-slate-400 uppercase tracking-[0.2em] mb-4 ml-1">Learning Direction</label>
          <div className="grid grid-cols-2 gap-4">
            {['Dutch', 'Spanish', 'French', 'German', 'Japanese', 'Korean', 'Italian', 'Portuguese'].map(l => (
              <button 
                key={l}
                onClick={() => save(l)}
                className={`py-5 rounded-[1.5rem] border-2 transition-all font-black uppercase tracking-widest text-sm ${lang === l ? 'border-indigo-600 bg-indigo-50 text-indigo-700 shadow-lg shadow-indigo-100' : 'border-slate-100 bg-white text-slate-400 hover:border-slate-300'}`}
              >
                {l}
              </button>
            ))}
          </div>
        </section>

        <section className="p-8 bg-slate-900 rounded-[2.5rem] text-white relative overflow-hidden">
          <div className="relative z-10">
            <h3 className="font-black text-2xl mb-3 tracking-tight">Knot Ledger</h3>
            <p className="text-slate-400 text-base leading-relaxed">
              Every word you capture is anchored locally. Your progress is offline-first, but our AI companions join you when you're connected.
            </p>
          </div>
          <SparklesIcon className="absolute -right-8 -bottom-8 w-32 h-32 text-slate-800 opacity-20" />
        </section>

        <section className="p-6 bg-amber-50 border border-amber-200 rounded-3xl">
          <h3 className="font-black text-amber-900 text-lg mb-2">AI Cost Warning</h3>
          <p className="text-sm text-amber-800 leading-relaxed">
            Auto-fill and story generation use Gemini API. Free-tier limits can be exhausted and paid billing may apply depending on your Google AI account settings.
          </p>
          {aiQuotaExceeded && (
            <p className="mt-3 text-sm font-bold text-amber-900">
              Quota is currently exhausted. AI buttons are disabled until quota resets or billing is enabled.
            </p>
          )}
        </section>
      </div>
    </div>
  );
};

// --- Main App ---

export default function App() {
  const [vocab, setVocab] = useState<WordEntry[]>([]);
  const [initialized, setInitialized] = useState(false);
  const [aiQuotaExceeded, setAiQuotaExceeded] = useState(localStorage.getItem('echoknot_ai_quota_exceeded') === '1');

  // Load from local storage
  useEffect(() => {
    const saved = localStorage.getItem('echoknot_vocab');
    if (saved) {
      try {
        setVocab(JSON.parse(saved));
      } catch (e) {
        console.error("Failed to parse vocab", e);
      }
    }
    setInitialized(true);
  }, []);

  // Save to local storage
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
    
    // Optimistic update
    setVocab(prev => [newEntry, ...prev]);

    // Async AI Expansion (Deep context fetch)
    try {
      const expansion = await expandWord(newEntry.word, newEntry.language);
      setVocab(prev => prev.map(v => v.id === newEntry.id ? { ...v, aiExpansion: expansion } : v));
    } catch (err) {
      if (isQuotaExceededError(err)) {
        markAIQuotaExceeded();
      }
      console.error("Linguistic expansion failed", err);
    }
  };

  const deleteWord = (id: string) => {
    if (window.confirm("Untie this knot forever?")) {
      setVocab(prev => prev.filter(v => v.id !== id));
    }
  };

  return (
    <Router>
      <div className="min-h-screen bg-slate-50 text-slate-900 pb-20 overflow-x-hidden">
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
