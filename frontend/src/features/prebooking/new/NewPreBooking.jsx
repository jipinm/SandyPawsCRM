import { useState } from 'react';
import Modal from '../../../components/ui/Modal.jsx';
import Button from '../../../components/ui/Button.jsx';
import CloseButton from '../../../components/ui/CloseButton.jsx';
import NewClientFields from './NewClientFields.jsx';
import RequestStep from './RequestStep.jsx';
import PetsStep from './PetsStep.jsx';
import { validateForm } from './validate.js';
import { toClientRecord } from './clientRecord.js';

const EMPTY_FORM = {
  newClient: {
    name: '',
    phoneCountry: 'AE',
    phoneNumber: '',
    email: '',
    addressLine1: '',
    addressLine2: '',
    city: '',
    region: '',
    postalCode: '',
    country: '',
  },
  direction: '',
  travelMode: '',
  prefs: '',
  pets: [{ name: '', type: '', breed: '', vaccines: [] }],
};

export default function NewPreBooking({ onClose, onSave, catalog }) {
  const [form, setForm] = useState(EMPTY_FORM);
  const [errors, setErrors] = useState({});
  const [saveError, setSaveError] = useState('');
  const [saving, setSaving] = useState(false);
  const [dirty, setDirty] = useState(false);
  const [confirmDiscard, setConfirmDiscard] = useState(false);

  const update = (changes) => {
    setDirty(true);
    setForm((f) => ({ ...f, ...changes }));
  };

  const requestClose = () => {
    if (saving) return;
    if (confirmDiscard) {
      setConfirmDiscard(false);
    } else if (dirty) {
      setConfirmDiscard(true);
    } else {
      onClose();
    }
  };

  const save = async (event) => {
    event.preventDefault();
    const found = validateForm(form);
    setErrors(found);
    if (Object.keys(found).length) return;
    setSaveError('');
    setSaving(true);
    try {
      await onSave({ ...form, newClient: toClientRecord(form.newClient) });
    } catch (error) {
      setSaveError(error instanceof Error ? error.message : 'Unable to save the pre-booking.');
    } finally {
      setSaving(false);
    }
  };

  return (
    <Modal onClose={requestClose} closeDisabled={saving} wide="xl" scrollable label="New Booking">
      <form onSubmit={save} className="booking-form flex min-h-0 flex-1 flex-col">
        <div className="flex shrink-0 items-center justify-between border-b border-line px-6 py-4">
          <h2 className="text-lg font-bold">New Booking</h2>
          <CloseButton onClick={requestClose} disabled={saving} />
        </div>
        <div className="booking-form-content min-h-0 flex-1 space-y-4 overflow-y-auto p-6 text-sm">
          {saveError && <p role="alert" className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{saveError}</p>}
          <NewClientFields
            values={form.newClient}
            errors={errors}
            onChange={(changes) => update({ newClient: { ...form.newClient, ...changes } })}
          />
          <RequestStep form={form} update={update} errors={errors} />
          <PetsStep form={form} update={update} errors={errors} catalog={catalog} />
        </div>
        <div className="flex shrink-0 justify-end gap-2 border-t border-line px-6 py-4">
          <Button type="button" onClick={requestClose} disabled={saving}>Cancel</Button>
          <Button type="submit" primary disabled={saving}>{saving ? 'Saving…' : 'Create Pre-booking'}</Button>
        </div>
      </form>
      {confirmDiscard && (
        <div className="fixed inset-0 z-[60] grid place-items-center bg-ink/35 p-4 backdrop-blur-sm" onClick={(event) => event.stopPropagation()}>
          <section
            role="dialog"
            aria-modal="true"
            aria-labelledby="discard-booking-title"
            className="w-full max-w-[390px] rounded-[14px] border border-line bg-white p-5 text-ink shadow-2xl"
          >
            <h2 id="discard-booking-title" className="text-2xl font-bold">Discard this pre-booking?</h2>
            <div className="mt-4 flex flex-wrap justify-end gap-2.5">
              <Button type="button" onClick={() => setConfirmDiscard(false)} autoFocus>Keep editing</Button>
              <Button type="button" primary onClick={onClose}>Discard</Button>
            </div>
          </section>
        </div>
      )}
    </Modal>
  );
}
