import { useState } from 'react';
import { arrivalFor, fail, prettyTime } from '../model.js';
import { Callout, ChoiceInput, Fields, SelectInput, SubCard, TextArea, TextInput } from '../formKit.jsx';
import { JourneyPicker } from './CheckinEditor.jsx';

const localDate = (value) => (value ? new Date(value).toISOString().slice(0, 10) : '');

function ReceiverForm({ caseItem, catalogs, index, submitRef }) {
  const journey = caseItem.journeys[index];
  const receiver = journey.receiver ?? {};
  const arrival = arrivalFor(caseItem, journey);
  const [form, setForm] = useState(() => ({
    choice: receiver.choice || 'Client pickup',
    agent: receiver.agent ?? '',
    status: receiver.status || 'Pending',
    respondedAt: receiver.respondedAt ?? '',
    responseFor: receiver.responseFor || arrival,
    departureStatus: receiver.departureStatus || 'Pending',
    notifiedAt: receiver.notifiedAt ?? '',
    availability: receiver.availability ?? '',
  }));
  const set = (key) => (value) => setForm((state) => ({ ...state, [key]: value }));
  const date = arrival.slice(0, 10);
  const holidays = catalogs.holidays.filter((holiday) =>
    holiday.CountryCode === journey.country && localDate(holiday.LocalDate) === date,
  );
  const agents = catalogs.agents.filter((agent) => agent.PhoneNumber || agent.Email).map((agent) => [
    String(agent.AgentId),
    `${agent.AgentName}${agent.CompanyName ? ` · ${agent.CompanyName}` : ''}`,
  ]);

  submitRef.current = (draft) => {
    const saved = Object.fromEntries(Object.entries(form).map(([key, value]) => [key, value.trim()]));
    if (saved.choice === 'Client pickup') {
      draft.journeys[index].receiver = { choice: saved.choice, availability: saved.availability };
    } else {
      if (!saved.agent) fail('Choose a destination agent from the database catalog.');
      if (saved.status !== 'Pending' && (!saved.respondedAt || !saved.responseFor)) {
        fail('Enter when the agent responded and which arrival time the response covers.');
      }
      draft.journeys[index].receiver = saved;
    }
    return 'Destination pickup saved.';
  };

  return (
    <>
      <SubCard>
        <h3 className="font-semibold">Expected arrival</h3>
        <p className="mt-1 text-sm">
          {arrival ? `${prettyTime(arrival)} · ${journey.zone || 'destination local time'}` : 'Arrival time to be scheduled'}
        </p>
      </SubCard>
      {holidays.length > 0 ? (
        <Callout warn>
          Destination holiday · {holidays.map((holiday) =>
            [holiday.HolidayName, holiday.RegionOrCity].filter(Boolean).join(' · '),
          ).join(', ')}. Confirm receiver availability.
        </Callout>
      ) : (
        <Callout>
          {date && journey.country
            ? 'No destination holiday is recorded for this country and date.'
            : 'Add the destination country and scheduled arrival to check recorded holidays.'}
        </Callout>
      )}
      <SubCard>
        <Fields>
          <SelectInput label="Pickup arrangement" options={['Client pickup', 'Agent pickup']} value={form.choice} onChange={set('choice')} />
          {form.choice === 'Client pickup' && (
            <div className="text-xs font-medium text-mute">
              Receiving client
              <p className="mt-1 break-words text-sm text-ink">{caseItem.client[0]} · {caseItem.client[2]}</p>
            </div>
          )}
          {form.choice === 'Agent pickup' && (
            <div className="sm:col-span-2">
              <Fields>
                <ChoiceInput
                  label="Destination agent"
                  options={agents}
                  value={form.agent}
                  onChange={(value) => setForm((state) => ({ ...state, agent: value, status: 'Pending', respondedAt: '', responseFor: arrival }))}
                />
                <SelectInput label="Agent pickup response" options={['Pending', 'Confirmed', 'Unavailable']} value={form.status} onChange={set('status')} />
                <TextInput label="Agent responded at (UAE local)" type="datetime-local" value={form.respondedAt} onChange={set('respondedAt')} />
                <TextInput label="Arrival covered by response (destination local)" type="datetime-local" value={form.responseFor} onChange={set('responseFor')} />
                <SelectInput label="Departure contact status" options={['Pending', 'Confirmed', 'Unavailable']} value={form.departureStatus} onChange={set('departureStatus')} />
                <TextInput label="Agent notified of departure (UAE local)" type="datetime-local" value={form.notifiedAt} onChange={set('notifiedAt')} />
              </Fields>
            </div>
          )}
          <TextArea label="Availability or handover notes" maxLength={500} value={form.availability} onChange={set('availability')} />
        </Fields>
      </SubCard>
    </>
  );
}

export default function ReceiverEditor({ caseItem, catalogs, submitRef }) {
  const [index, setIndex] = useState('0');
  return (
    <>
      <JourneyPicker caseItem={caseItem} index={index} onChange={setIndex} />
      <ReceiverForm key={index} caseItem={caseItem} catalogs={catalogs} index={index} submitRef={submitRef} />
    </>
  );
}
