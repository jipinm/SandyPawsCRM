import { useEffect, useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import { MobileSidebar, Sidebar } from './components/layout/Sidebar.jsx';
import Header from './components/layout/Header.jsx';
import ScrollProgress from './components/layout/ScrollProgress.jsx';
import Toast from './components/ui/Toast.jsx';
import Dashboard from './features/dashboard/Dashboard.jsx';
import PreBookingList from './features/prebooking/PreBookingList.jsx';
import BookingDetail from './features/prebooking/BookingDetail.jsx';
import NewPreBooking from './features/prebooking/new/NewPreBooking.jsx';
import PostBooking from './features/postbooking/PostBooking.jsx';
import { useTransientState } from './hooks/useTimers.js';
import { fadeIn } from './lib/motion.js';
import { httpClient, setAccessToken } from './shared/httpClient.js';
import Button from './components/ui/Button.jsx';

/** The signed-in app shell: navigation, current view, dialogs and toasts. */
export default function Workspace({ store, user, onSignOut }) {
  const { bookings, findClient } = store;
  const [view, setView] = useState('dash');
  const [filter, setFilter] = useState('');
  const [postTarget, setPostTarget] = useState(null);
  const [selectedId, setSelectedId] = useState(null);
  const [creating, setCreating] = useState(false);
  const [menuOpen, setMenuOpen] = useState(false);
  const [toast, say] = useTransientState(3200);
  const [highlightId, highlight] = useTransientState(2400);

  useEffect(() => {
    void store.load();
  }, [store.load]);

  const selected = bookings.find((b) => b.id === selectedId);

  const go = (nextView, nextFilter, nextTarget = null) => {
    setView(nextView);
    if (nextFilter !== undefined) setFilter(nextFilter);
    setPostTarget(nextView === 'post' ? nextTarget : null);
    setMenuOpen(false);
  };

  const cycleVaccine = async (id, petIndex, vaccine) => {
    try {
      await store.cycleVaccine(id, petIndex, vaccine);
      say(`${vaccine} status updated`);
    } catch (error) {
      say(`Unable to update ${vaccine}: ${error.message}`);
    }
  };

  const save = async (draft) => {
    const record = await store.createBooking(draft);
    setCreating(false);
    setView('pre');
    setFilter('');
    highlight(record.id);
    say(
      record.dir === 'Export'
        ? `${record.ref} saved. Post-Booking case created and intake review queued.`
        : `${record.ref} saved in Pre-Booking (import).`,
    );
  };

  const pageProps = { bookings, findClient, onOpen: setSelectedId, onNew: () => setCreating(true) };
  const navProps = { view, onNavigate: go, onUnavailable: say };

  return (
    <div className="min-h-screen lg:grid lg:grid-cols-[240px_1fr]">
      <ScrollProgress />
      <Sidebar {...navProps} />
      <MobileSidebar {...navProps} open={menuOpen} onClose={() => setMenuOpen(false)} />

      <div className="min-w-0">
        <Header
          bookings={bookings}
          findClient={findClient}
          onOpen={setSelectedId}
          onMenu={() => setMenuOpen(true)}
          user={user}
          onSignOut={async () => {
            try {
              await httpClient.post('/auth/logout', {});
              setAccessToken(null);
              onSignOut();
            } catch (error) {
              say(`Unable to sign out: ${error.message}`);
            }
          }}
        />
        <AnimatePresence mode="wait">
          <motion.main key={view} {...fadeIn} className="mx-auto w-full max-w-[1260px] p-[30px_24px_52px] max-sm:p-[30px_14px_52px]">
            {!store.loaded && store.loading && <p role="status" className="rounded-xl border border-line bg-white p-5 text-sm text-mute">Loading application data…</p>}
            {!store.loading && store.loadError && (
              <section role="alert" className="rounded-xl border border-red-200 bg-white p-5">
                <h1 className="font-semibold">{store.loaded ? 'Application data could not be refreshed' : 'Unable to load application data'}</h1>
                <p className="mt-1 text-sm text-mute">{store.loadError}</p>
                {store.loaded && <p className="mt-1 text-sm text-mute">Showing the last successfully loaded records.</p>}
                <Button primary className="mt-4" onClick={() => { void store.load(); }}>Retry</Button>
              </section>
            )}
            {(store.loaded || (!store.loading && !store.loadError)) && view === 'dash' ? (
              <Dashboard {...pageProps} dashboard={store.dashboard} onNavigate={go} />
            ) : (store.loaded || (!store.loading && !store.loadError)) && view === 'post' ? (
              <PostBooking key={JSON.stringify(postTarget)} store={store} initialTarget={postTarget} />
            ) : store.loaded || (!store.loading && !store.loadError) ? (
              <PreBookingList {...pageProps} filter={filter} onFilter={setFilter} highlightId={highlightId} />
            ) : null}
            {store.loaded && store.loading && <p role="status" className="mt-3 text-xs text-mute">Refreshing application data…</p>}
          </motion.main>
        </AnimatePresence>
      </div>

      <AnimatePresence>
        {selected && (
          <BookingDetail
            key="detail"
            booking={selected}
            client={findClient(selected.cid)}
            onClose={() => setSelectedId(null)}
            onVaccine={cycleVaccine}
          />
        )}
      </AnimatePresence>
      <AnimatePresence>
        {creating && <NewPreBooking key="new" onClose={() => setCreating(false)} onSave={save} catalog={store.catalog} />}
      </AnimatePresence>

      <Toast message={toast} />
    </div>
  );
}
