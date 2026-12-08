import { useState } from 'react';
import { motion } from 'framer-motion';
import Paw from '../../components/ui/Paw.jsx';
import { inputClass } from '../../components/ui/Field.jsx';
import { pop } from '../../lib/motion.js';
import { httpClient, setAccessToken } from '../../shared/httpClient.js';

export default function Login({ onSignIn, initialError = '' }) {
  const [busy, setBusy] = useState(false);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState(initialError);

  const submit = async (event) => {
    event.preventDefault();
    if (busy) return;
    setBusy(true);
    setError('');
    try {
      const response = await httpClient.post('/auth/login', { email, password });
      setAccessToken(response.access_token);
      onSignIn(response.user);
    } catch (caught) {
      setError(caught.message);
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="min-h-screen grid place-items-center p-4 bg-gradient-to-br from-paper to-orange-50">
      <motion.form
        {...pop}
        onSubmit={submit}
        className="w-full max-w-sm bg-white rounded-2xl shadow-c border border-line p-8"
      >
        <div className="flex items-center gap-3">
          <motion.span
            initial={{ rotate: -20, scale: 0.6 }}
            animate={{ rotate: 0, scale: 1 }}
            transition={{ type: 'spring', stiffness: 260, damping: 14, delay: 0.1 }}
            className="grid place-items-center w-12 h-12 rounded-xl bg-ink text-brand"
          >
            <Paw size={28} />
          </motion.span>
          <div>
            <p className="text-lg font-bold leading-tight">Sandypaws CRM</p>
            <p className="text-xs text-mute">Pet relocation operations</p>
          </div>
        </div>
        <h1 className="mt-7 text-xl font-semibold">Sign in</h1>
        <p className="text-sm text-mute">Use your authorised Sandypaws account.</p>
        <label className="block mt-5 text-xs font-medium text-mute">
          Email
          <input type="email" required className={`${inputClass} mt-1`} value={email} onChange={(event) => setEmail(event.target.value)} />
        </label>
        <label className="block mt-4 text-xs font-medium text-mute">
          Password
          <input type="password" required className={`${inputClass} mt-1`} value={password} onChange={(event) => setPassword(event.target.value)} />
        </label>
        {error && <p role="alert" className="mt-3 text-sm text-red-700">{error}</p>}
        <button className="mt-6 w-full rounded-lg bg-brandd py-2.5 text-sm font-semibold text-white hover:bg-ink transition active:scale-95 flex justify-center gap-2">
          {busy && <span className="w-4 h-4 border-2 border-white/40 border-t-white rounded-full animate-spin" />}
          {busy ? 'Signing in' : 'Sign in'}
        </button>
      </motion.form>
    </div>
  );
}
