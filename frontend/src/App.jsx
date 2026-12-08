import { useEffect, useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import Login from './features/auth/Login.jsx';
import Workspace from './Workspace.jsx';
import { useBookingStore } from './hooks/useBookingStore.js';
import { HttpError, httpClient, setAuthExpiredHandler } from './shared/httpClient.js';

export default function App() {
  const [signedIn, setSignedIn] = useState(false);
  const [checkingSession, setCheckingSession] = useState(true);
  const [user, setUser] = useState(null);
  const [sessionError, setSessionError] = useState('');
  const store = useBookingStore();

  useEffect(() => {
    httpClient.get('/auth/me')
      .then((response) => {
        setUser(response.user);
        setSignedIn(true);
      })
      .catch((error) => {
        if (!(error instanceof HttpError) || error.status !== 401) {
          setSessionError(error instanceof Error ? error.message : 'Unable to verify your session.');
        }
        setSignedIn(false);
      })
      .finally(() => setCheckingSession(false));
  }, []);

  useEffect(() => {
    if (!signedIn) return undefined;
    setAuthExpiredHandler(() => {
      setSessionError('Your session expired. Please sign in again.');
      setUser(null);
      setSignedIn(false);
    });
    return () => setAuthExpiredHandler(null);
  }, [signedIn]);

  if (checkingSession) {
    return <div className="grid min-h-screen place-items-center bg-paper text-sm text-mute">Loading…</div>;
  }

  return (
    <AnimatePresence mode="wait">
      <motion.div
        key={signedIn ? 'app' : 'login'}
        initial={{ opacity: 0 }}
        animate={{ opacity: 1 }}
        exit={{ opacity: 0 }}
        transition={{ duration: 0.2 }}
      >
        {signedIn ? (
          <Workspace store={store} user={user} onSignOut={() => { setUser(null); setSignedIn(false); }} />
        ) : (
          <Login
            initialError={sessionError}
            onSignIn={(authenticatedUser) => {
              setUser(authenticatedUser);
              setSessionError('');
              setSignedIn(true);
            }}
          />
        )}
      </motion.div>
    </AnimatePresence>
  );
}
