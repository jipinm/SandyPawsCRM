import { useState } from 'react';
import { AnimatePresence } from 'framer-motion';
import CaseView from './CaseView.jsx';
import PostBookingDialog from './PostBookingDialog.jsx';
import QueueView from './QueueView.jsx';
import { workspaceModules } from './model.js';

const NO_FILTERS = { search: '', stage: '', assignment: '' };

/** Post-Booking work queue and database-backed case modules. */
export default function PostBooking({ store, initialTarget }) {
  const [view, setView] = useState(initialTarget?.caseId ? 'case' : 'queue');
  const [filters, setFilters] = useState(() => ({
    ...NO_FILTERS,
    stage: initialTarget?.stage ?? '',
    departuresNext7Days: initialTarget?.departuresNext7Days ?? false,
    planningList: initialTarget?.planningList ?? false,
  }));
  const [currentId, setCurrentId] = useState(initialTarget?.caseId ?? null);
  const [dialog, setDialog] = useState(() => (
    initialTarget?.caseId && initialTarget?.module
      ? { type: initialTarget.module, caseId: initialTarget.caseId }
      : null
  ));
  const [notice, setNotice] = useState('');

  const cases = store.postCases;
  const current = cases.find((item) => item.id === currentId);
  const dialogCase = dialog && cases.find((item) => item.id === dialog.caseId);
  const availableModules = dialogCase ? [
    ...(dialogCase.stage === 0 ? [['approval', '', true]] : []),
    ...workspaceModules(dialogCase),
  ] : [];
  const requestedModule = dialog && availableModules.find(([id]) => id === dialog.type);
  const canOpenDialog = dialog?.type === 'approval'
    ? dialogCase?.stage === 0
    : !!requestedModule?.[2];

  const toQueue = () => {
    setView('queue');
    setNotice('');
    window.scrollTo(0, 0);
  };

  const save = async (type, draft, message) => {
    await store.savePostCase(type, draft);
    setDialog(null);
    setNotice(message);
    window.scrollTo(0, 0);
  };

  return (
    <div>
      {dialog && dialogCase && !canOpenDialog && (
        <p role="status" className="mb-[14px] rounded-lg bg-orange-50 px-3 py-[10px] text-sm font-medium text-ink">
          This action is not currently available for the case. The case workspace is open instead.
        </p>
      )}
      {notice && (
        <p role="status" className="mb-[14px] rounded-lg bg-green-100 px-3 py-[10px] text-sm font-medium text-green-800">{notice}</p>
      )}
      {view === 'queue' && (
        <QueueView
          cases={cases}
          catalogs={store.postCatalogs}
          filters={filters}
          onFilters={setFilters}
          onOpen={(id) => { setCurrentId(id); setNotice(''); setView('case'); }}
        />
      )}
      {view === 'case' && current && (
        <CaseView caseItem={current} onBack={toQueue} onModule={(type) => setDialog({ type, caseId: current.id })} />
      )}
      <AnimatePresence>
        {dialogCase && canOpenDialog && (
          <PostBookingDialog
            key={`${dialog.type}-${dialog.caseId}`}
            type={dialog.type}
            caseItem={dialogCase}
            catalogs={store.postCatalogs}
            onClose={() => setDialog(null)}
            onSave={save}
          />
        )}
      </AnimatePresence>
    </div>
  );
}
