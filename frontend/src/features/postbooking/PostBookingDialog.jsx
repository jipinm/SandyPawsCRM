import { useRef, useState } from 'react';
import ModuleDialog from './ModuleDialog.jsx';
import { ApprovalEditor, PaymentEditor } from './editors/SimpleEditors.jsx';
import JourneyEditor from './editors/JourneyEditor.jsx';
import MoccaeEditor from './editors/MoccaeEditor.jsx';
import CheckinEditor from './editors/CheckinEditor.jsx';
import ReceiverEditor from './editors/ReceiverEditor.jsx';
import TasksEditor from './editors/TasksEditor.jsx';
import { FormError, MODULES, AWAIT_PAYMENT } from './model.js';

const EDITORS = {
  approval: ApprovalEditor,
  payment: PaymentEditor,
  journey: JourneyEditor,
  moccae: MoccaeEditor,
  checkin: CheckinEditor,
  receiver: ReceiverEditor,
  tasks: TasksEditor,
};

const SAVE_LABELS = {
  approval: 'Approve intake',
  journey: 'Save journey',
  moccae: 'Save inspection',
  checkin: 'Save check-in',
  receiver: 'Save receiver',
  tasks: 'Save task',
};

function paymentMeta(caseItem) {
  if (caseItem.paid) return { title: MODULES.payment, saveLabel: '' };
  return {
    title: MODULES.payment,
    saveLabel: caseItem.stage === AWAIT_PAYMENT ? 'Confirm down payment' : '',
  };
}

function dialogMeta(type, caseItem) {
  if (type === 'payment') return paymentMeta(caseItem);
  const titles = { approval: 'Approve Intake' };
  return { title: titles[type] ?? MODULES[type], saveLabel: SAVE_LABELS[type] };
}

/**
 * The editor validates a case draft; the API performs and persists the requested operation.
 */
export default function PostBookingDialog({ type, caseItem, catalogs, onClose, onSave }) {
  const Editor = EDITORS[type];
  const submitRef = useRef(null);
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);
  const { title, saveLabel } = dialogMeta(type, caseItem);

  const submit = async () => {
    if (saving || !submitRef.current) return;
    setError('');
    const draft = structuredClone(caseItem);
    setSaving(true);
    try {
      const message = submitRef.current(draft);
      await onSave(type, draft, message);
    } catch (problem) {
      if (problem instanceof FormError || problem instanceof Error) {
        setError(problem.message);
        return;
      }
      throw problem;
    } finally {
      setSaving(false);
    }
  };

  return (
    <ModuleDialog
      title={title}
      caseLine={`${caseItem.id} · ${caseItem.client[0]}`}
      saveLabel={saveLabel}
      error={error}
      saving={saving}
      onClose={onClose}
      onSubmit={submit}
    >
      <Editor caseItem={caseItem} catalogs={catalogs} submitRef={submitRef} />
    </ModuleDialog>
  );
}
