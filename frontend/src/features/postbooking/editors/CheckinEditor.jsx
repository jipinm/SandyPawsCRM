import { useState } from 'react';
import { ANSWERS, fail, journeyTitle, operationsTasks } from '../model.js';
import { ChoiceInput, Fields, Muted, PetChecks, SelectInput, SubCard, TextInput, toggleIn } from '../formKit.jsx';

export function JourneyPicker({ caseItem, index, onChange }) {
  return (
    <SelectInput
      label="Journey"
      value={index}
      onChange={onChange}
      options={caseItem.journeys.map((j, i) => [String(i), journeyTitle(caseItem, j, i)])}
    />
  );
}

function CheckinForm({ caseItem, index, submitRef }) {
  const j = caseItem.journeys[index];
  const c = j.checkin ?? { crate: {} };
  const manifest = caseItem.mode === 'cargo';
  const [f, setF] = useState(() => ({
    confirmation: c.confirmation || 'Pending',
    confirmedAt: c.confirmedAt ?? '',
    assistance: c.assistance ?? '',
    taxi: c.taxi ?? '',
    cargoChoice: c.cargoChoice ?? '',
    task: c.task ?? '',
    pickupAt: c.pickupAt ?? '',
    pickup: c.pickup ?? '',
    terminal: c.terminal ?? '',
    travellers: c.travellers ?? '',
    luggage: c.luggage ?? '',
    transferPets: c.transferPets ?? j.pets,
    crate: { ...(c.crate ?? {}) },
  }));
  const set = (key) => (value) => setF((s) => ({ ...s, [key]: value }));
  const hasTransfer = manifest ? f.cargoChoice === 'SandyPaws pickup' : f.taxi === 'Yes';

  submitRef.current = (draft) => {
    const target = draft.journeys[index];
    const saved = {
      confirmation: f.confirmation, confirmedAt: f.confirmedAt.trim(),
      assistance: manifest ? '' : f.assistance, taxi: manifest ? '' : f.taxi, cargoChoice: manifest ? f.cargoChoice : '',
      task: f.task, pickupAt: f.pickupAt.trim(), pickup: f.pickup.trim(), terminal: f.terminal.trim(),
      travellers: manifest ? '' : String(f.travellers).trim(), luggage: manifest ? '' : String(f.luggage).trim(),
    };
    const transfer = saved.taxi === 'Yes' || saved.cargoChoice === 'SandyPaws pickup';
    if (saved.confirmation === 'Confirmed' && !saved.confirmedAt) fail('Enter the time the client confirmed.');
    if (transfer && !saved.pickupAt) fail('Enter the scheduled pickup time for the transfer.');
    if (manifest && transfer && !saved.task) fail('Assign a Ground Logistics task for cargo pickup.');
    if (!transfer) for (const field of ['task', 'pickupAt', 'pickup', 'terminal', 'travellers', 'luggage']) saved[field] = '';
    saved.transferPets = transfer ? f.transferPets : [];
    saved.crate = Object.fromEntries(saved.transferPets.map((i) => [i, (f.crate[i] ?? '').trim()]));
    target.checkin = saved;
    return 'Flight-day check-in saved.';
  };

  return (
    <>
      <SubCard>
        <Fields>
          <SelectInput label="Client confirmation" options={['Pending', 'Confirmed', 'Declined']} value={f.confirmation} onChange={set('confirmation')} />
          <TextInput label="Client confirmed at (UAE local)" type="datetime-local" value={f.confirmedAt} onChange={set('confirmedAt')} />
          {manifest ? (
            <ChoiceInput label="Cargo check-in" options={['SandyPaws pickup', 'Client self-check-in']} value={f.cargoChoice} onChange={set('cargoChoice')} />
          ) : (
            <>
              <SelectInput label="Airport assistance required" options={ANSWERS} value={f.assistance} onChange={set('assistance')} />
              <SelectInput label="Taxi required" options={ANSWERS} value={f.taxi} onChange={set('taxi')} />
            </>
          )}
        </Fields>
      </SubCard>
      {hasTransfer && (
        <SubCard className="space-y-3">
          <h3 className="font-semibold">{manifest ? 'Cargo pet pickup' : 'Passenger taxi'}</h3>
          <Fields>
            {manifest && <ChoiceInput label="Assigned PRO task" options={operationsTasks(caseItem, 'Ground Logistics')} value={f.task} onChange={set('task')} />}
            <TextInput label="Scheduled pickup (UAE local)" type="datetime-local" required value={f.pickupAt} onChange={set('pickupAt')} />
            <TextInput label="Pickup address" value={f.pickup} onChange={set('pickup')} />
            <div className="text-xs font-medium text-mute">
              Drop-off airport
              <p className="mt-1 text-sm text-ink">{j.origin || '—'}</p>
            </div>
            <TextInput label="Drop-off terminal or cargo location" value={f.terminal} onChange={set('terminal')} />
            {!manifest && (
              <>
                <TextInput label="Travellers" type="number" min="0" value={f.travellers} onChange={set('travellers')} />
                <TextInput label="Luggage items" type="number" min="0" value={f.luggage} onChange={set('luggage')} />
              </>
            )}
            <PetChecks
              name="transferPets"
              pets={caseItem.pets}
              indices={j.pets}
              selected={f.transferPets}
              onToggle={(i, on) => setF((s) => ({ ...s, transferPets: toggleIn(s.transferPets, i, on) }))}
            />
            {j.pets.filter((i) => f.transferPets.includes(i)).map((i) => (
              <TextInput
                key={i}
                label={`${caseItem.pets[i].name || `Pet ${Number(i) + 1}`} · crate size`}
                value={f.crate[i] ?? ''}
                onChange={(v) => setF((s) => ({ ...s, crate: { ...s.crate, [i]: v } }))}
              />
            ))}
          </Fields>
          {manifest && <Muted>Assign a PRO and confirm pickup time before cargo dispatch.</Muted>}
        </SubCard>
      )}
    </>
  );
}

export default function CheckinEditor({ caseItem, submitRef }) {
  const [index, setIndex] = useState('0');
  return (
    <>
      <JourneyPicker caseItem={caseItem} index={index} onChange={setIndex} />
      <CheckinForm key={index} caseItem={caseItem} index={index} submitRef={submitRef} />
    </>
  );
}
