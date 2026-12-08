import { useState } from 'react';
import { Callout, CheckBox, ChoiceInput, Fields, SelectInput, SubCard, TextArea, TextInput, SwitchButton } from '../formKit.jsx';
import { fail, moccaeUnlockField, prettyTime } from '../model.js';

function taskOptions(caseItem, currentTaskId) {
  return [
    ['', 'No linked task'],
    ...caseItem.tasks
      .filter((task) => task.team === 'Ground Logistics'
        && task.assignee
        && (!['Completed', 'Reassigned'].includes(task.status) || String(task.id) === currentTaskId))
      .map((task) => [String(task.id), `${task.type} · ${task.assigneeName || task.team}`]),
  ];
}

function VisitForm({ caseItem, index, submitRef }) {
  const visit = caseItem.visits[index] ?? { pets: {} };
  const [form, setForm] = useState(() => ({
    arrangement: visit.arrangement || 'Client visit',
    confirmation: visit.confirmation || 'Pending',
    appointment: visit.appointment ?? '',
    task: visit.task || '',
    pickedUp: visit.pickedUp ?? '',
    returned: visit.returned ?? '',
    arrived: visit.arrived ?? '',
    exited: visit.exited ?? '',
    sameAddress: Boolean(visit.sameAddress),
    pickup: visit.pickup ?? '',
    returnAddress: visit.returnAddress ?? '',
    outcomes: caseItem.pets.map((_, petIndex) => {
      const outcome = visit.pets[petIndex] ?? {};
      return {
        include: Boolean(visit.pets[petIndex]) || !Object.keys(visit.pets).length,
        approval: outcome.approval || 'Pending',
        inspected: outcome.inspected ?? '',
        decision: outcome.decision ?? '',
        inspectionNotes: outcome.inspectionNotes ?? '',
      };
    }),
  }));
  const set = (key) => (value) => setForm((state) => ({ ...state, [key]: value }));
  const pickup = form.arrangement === 'PRO Pickup';
  const confirmed = form.confirmation === 'Confirmed';
  const ready = confirmed && Boolean(form[moccaeUnlockField(form.arrangement)]);
  const setOutcome = (petIndex, key, value) =>
    setForm((state) => ({
      ...state,
      outcomes: state.outcomes.map((outcome, index) => (index === petIndex ? { ...outcome, [key]: value } : outcome)),
    }));

  submitRef.current = (draft) => {
    const saved = {
      arrangement: form.arrangement,
      confirmation: form.confirmation,
      appointment: form.appointment.trim(),
      task: pickup ? form.task : '',
      pickedUp: pickup ? form.pickedUp.trim() : '',
      returned: pickup ? form.returned.trim() : '',
      arrived: pickup ? '' : form.arrived.trim(),
      exited: pickup ? '' : form.exited.trim(),
      sameAddress: pickup && form.sameAddress,
      pickup: pickup ? form.pickup.trim() : '',
      returnAddress: pickup ? (form.sameAddress ? form.pickup.trim() : form.returnAddress.trim()) : '',
      pets: visit.pets ?? {},
    };
    if (pickup && saved.pickedUp && !saved.task) {
      fail('Select a Ground Logistics task before recording the pet pickup time.');
    }
    const canRecordOutcomes = saved.confirmation === 'Confirmed' && Boolean(saved[moccaeUnlockField(saved.arrangement)]);
    if (canRecordOutcomes) {
      saved.pets = Object.fromEntries(form.outcomes
        .map((outcome, petIndex) => [String(petIndex), outcome])
        .filter(([, outcome]) => outcome.include)
        .map(([petIndex, outcome]) => [petIndex, {
          approval: outcome.approval,
          inspected: outcome.inspected.trim(),
          decision: outcome.decision.trim(),
          inspectionNotes: outcome.inspectionNotes.trim(),
        }]));
      if (!Object.keys(saved.pets).length) fail('Include at least one pet in the inspection visit.');
      if (Object.values(saved.pets).some((outcome) => outcome.approval !== 'Pending' && !outcome.decision)) {
        fail('Enter a decision time for every pet with an approval decision.');
      }
    }
    if (index === '') draft.visits.push(saved);
    else draft.visits[index] = { ...visit, ...saved };
    return 'MOCCAE inspection saved.';
  };

  return (
    <>
      <SubCard>
        <Fields>
          <SelectInput label="Visit arrangement" options={['Client visit', 'PRO Pickup']} value={form.arrangement} onChange={set('arrangement')} />
          <SelectInput label="Client confirmation" options={['Pending', 'Confirmed', 'Declined']} value={form.confirmation} onChange={set('confirmation')} />
          <TextInput label="Appointment" type="datetime-local" value={form.appointment} onChange={set('appointment')} />
        </Fields>
      </SubCard>

      {pickup ? (
        <SubCard>
          <Fields>
            <ChoiceInput label="Ground Logistics task" options={taskOptions(caseItem, form.task)} value={form.task} onChange={set('task')} />
            <TextInput label="Pet pickup time" type="datetime-local" value={form.pickedUp} onChange={set('pickedUp')} />
            <TextInput label="Pet return time" type="datetime-local" value={form.returned} onChange={set('returned')} />
            <TextArea label="Pickup address" value={form.pickup} onChange={set('pickup')} />
            <CheckBox label="Same as pickup address" checked={form.sameAddress} onChange={set('sameAddress')} />
            <TextArea label="Return address" value={form.sameAddress ? form.pickup : form.returnAddress} onChange={set('returnAddress')} disabled={form.sameAddress} />
          </Fields>
        </SubCard>
      ) : (
        <SubCard>
          <Fields>
            <TextInput label="Client arrival" type="datetime-local" value={form.arrived} onChange={set('arrived')} />
            <TextInput label="Client exit" type="datetime-local" value={form.exited} onChange={set('exited')} />
          </Fields>
        </SubCard>
      )}

      {confirmed && (
        <section className="space-y-3">
          <Callout role="status">
            {ready
              ? 'Record each travelling pet’s inspection outcome.'
              : `Enter ${pickup ? 'pet pickup time' : 'client arrival'} to edit the pet inspection outcomes.`}
          </Callout>
          <fieldset disabled={!ready} className="space-y-3 disabled:opacity-60">
            {caseItem.pets.map((pet, petIndex) => {
              const outcome = form.outcomes[petIndex];
              return (
                <SubCard key={pet.id}>
                  <div className="mb-2 flex flex-wrap items-center justify-between gap-2">
                    <h3 className="font-semibold">{pet.name || `Pet ${petIndex + 1}`}</h3>
                    <CheckBox label="Include in visit" checked={outcome.include} onChange={(on) => setOutcome(petIndex, 'include', on)} />
                  </div>
                  <Fields>
                    <SelectInput label="Approval status" options={['Pending', 'Approved', 'Not approved']} value={outcome.approval} onChange={(value) => setOutcome(petIndex, 'approval', value)} />
                    <TextInput label="Inspection completed (UAE local)" type="datetime-local" value={outcome.inspected} onChange={(value) => setOutcome(petIndex, 'inspected', value)} />
                    <TextInput label="Decision time (UAE local)" type="datetime-local" value={outcome.decision} onChange={(value) => setOutcome(petIndex, 'decision', value)} />
                    <TextArea label="Inspection notes" maxLength={500} value={outcome.inspectionNotes} onChange={(value) => setOutcome(petIndex, 'inspectionNotes', value)} />
                  </Fields>
                </SubCard>
              );
            })}
          </fieldset>
        </section>
      )}
      {visit.appointment && <Callout>Scheduled at {prettyTime(visit.appointment)}.</Callout>}
    </>
  );
}

export default function MoccaeEditor({ caseItem, submitRef }) {
  const [index, setIndex] = useState(caseItem.visits.length ? '0' : '');
  return (
    <>
      {caseItem.visits.length > 0 && (
        <div className="flex flex-wrap gap-2" role="group" aria-label="MOCCAE visits">
          {caseItem.visits.map((visit, visitIndex) => (
            <SwitchButton key={visit.id} active={index === String(visitIndex)} onClick={() => setIndex(String(visitIndex))}>
              Visit {visitIndex + 1}
            </SwitchButton>
          ))}
          <SwitchButton active={index === ''} onClick={() => setIndex('')}>+ Add visit</SwitchButton>
        </div>
      )}
      <VisitForm key={index} caseItem={caseItem} index={index} submitRef={submitRef} />
    </>
  );
}
