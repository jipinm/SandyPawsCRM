import { useState } from 'react';
import { ChoiceInput, Fields, PetChecks, SubCard, SwitchButton, TextInput, toggleIn } from '../formKit.jsx';
import { arrivalFor, fail, journeyTitle } from '../model.js';
import { createFlightLeg, moveFlightLeg, normalizeFlightLegs, validateFlightLegs } from '../journeyEditorModel.js';

function initialForm(caseItem, journey) {
  const record = journey ?? { pets: caseItem.pets.map((_, index) => String(index)), legs: [] };
  const legs = (record.legs ?? []).map((leg) => ({ ...leg }));
  const firstLeg = legs[0];
  const lastLeg = legs.at(-1);
  return {
    pets: record.pets,
    booked: record.booked ? 'yes' : 'no',
    month: record.month ?? '',
    country: record.country ?? '',
    city: record.city ?? '',
    zone: record.zone ?? '',
    origin: record.origin ?? '',
    destination: record.destination ?? '',
    awb: record.awb ?? '',
    ticket: record.ticket ?? '',
    cargoType: record.cargoType ?? '',
    vehicle: record.vehicle ?? '',
    roadOrigin: record.roadOrigin ?? '',
    roadDestination: record.roadDestination ?? '',
    roadDepart: record.roadDepart ?? '',
    roadArrive: record.roadArrive ?? '',
    flight: firstLeg?.flight ?? record.flight ?? '',
    carrier: firstLeg?.carrier ?? record.carrier ?? '',
    departure: firstLeg?.depart ?? record.departure ?? '',
    arrival: lastLeg?.arrive ?? record.arrival ?? '',
    legs,
  };
}

function JourneyForm({ caseItem, index, submitRef }) {
  const air = caseItem.mode !== 'land';
  const manifest = caseItem.mode === 'cargo';
  const originAirports = caseItem.mode === 'jet' ? ['DXB', 'AUH', 'DWC'] : ['DXB', 'AUH', 'DWC', 'SHJ'];
  const [form, setForm] = useState(() => initialForm(caseItem, caseItem.journeys[index]));
  const set = (key) => (value) => setForm((state) => {
    const next = { ...state, [key]: value };
    if (key === 'origin' && state.legs.length) {
      next.legs = state.legs.map((leg, legIndex) => legIndex === 0 ? { ...leg, from: value } : leg);
    }
    if (key === 'destination' && state.legs.length) {
      next.legs = state.legs.map((leg, legIndex) => (
        legIndex === state.legs.length - 1 ? { ...leg, to: value } : leg
      ));
    }
    return next;
  });
  const updateLeg = (legIndex, key, value) => setForm((state) => {
    const legs = state.legs.map((leg, index) => index === legIndex ? { ...leg, [key]: value } : leg);
    return {
      ...state,
      legs,
      ...(key === 'from' && legIndex === 0 ? { origin: value } : {}),
      ...(key === 'to' && legIndex === legs.length - 1 ? { destination: value } : {}),
    };
  });
  const updateBooked = (value) => setForm((state) => ({
    ...state,
    booked: value,
    legs: value === 'yes' && !state.legs.length
      ? [createFlightLeg(state.origin, state.destination)]
      : state.legs,
  }));
  const addLeg = () => setForm((state) => {
    const previous = state.legs.at(-1);
    return {
      ...state,
      legs: [...state.legs, createFlightLeg(previous?.to || state.origin, state.destination)],
    };
  });
  const removeLeg = (legIndex) => setForm((state) => {
    const legs = state.legs.filter((_, index) => index !== legIndex);
    return {
      ...state,
      legs,
      origin: legs[0]?.from || state.origin,
      destination: legs.at(-1)?.to || state.destination,
    };
  });
  const reorderLeg = (legIndex, direction) => setForm((state) => {
    const legs = moveFlightLeg(state.legs, legIndex, direction);
    return {
      ...state,
      legs,
      origin: legs[0]?.from || state.origin,
      destination: legs.at(-1)?.to || state.destination,
    };
  });
  const booked = form.booked === 'yes';
  const allPets = caseItem.pets.map((_, petIndex) => String(petIndex));

  submitRef.current = (draft) => {
    const journey = Object.fromEntries(
      Object.entries(form).map(([key, value]) => [key, typeof value === 'string' ? value.trim() : value]),
    );
    journey.country = journey.country.toUpperCase();
    journey.origin = journey.origin.toUpperCase();
    journey.destination = journey.destination.toUpperCase();
    journey.pets = form.pets;
    if (!journey.pets.length) fail('Select at least one pet for this journey.');

    const previous = draft.journeys[index];
    journey.booked = air && booked;
    journey.legs = [];
    if (air) {
      if (!journey.country || !journey.city || !journey.origin || !journey.destination) {
        fail('Enter the destination country and city and both airports.');
      }
      if (journey.booked) {
        if (manifest && !journey.awb) fail('Enter the air waybill number.');
        journey.legs = normalizeFlightLegs(form.legs);
        const legError = validateFlightLegs(journey.legs, journey.origin, journey.destination);
        if (legError) fail(legError);
        journey.flight = journey.legs[0].flight;
        journey.carrier = journey.legs[0].carrier;
        journey.departure = journey.legs[0].depart;
        journey.arrival = journey.legs.at(-1).arrive;
        journey.month = '';
      } else {
        if (!journey.month) fail('Enter the planned travel month and year.');
        Object.assign(journey, { awb: '', flight: '', carrier: '', departure: '', arrival: '' });
      }
    } else {
      journey.month = '';
      journey.booked = false;
      journey.legs = [];
      if (journey.roadDepart && journey.roadArrive && new Date(journey.roadArrive) < new Date(journey.roadDepart)) {
        fail('Arrival time must be after departure time.');
      }
    }

    journey.receiver = previous?.receiver ?? null;
    journey.checkin = previous?.checkin ?? null;
    if (journey.receiver?.choice === 'Agent pickup'
      && (arrivalFor(draft, previous) !== arrivalFor(draft, journey) || previous.zone !== journey.zone)) {
      journey.receiver = { ...journey.receiver, status: 'Pending', responseFor: '', respondedAt: '' };
    }
    if (journey.checkin?.transferPets) {
      journey.checkin = {
        ...journey.checkin,
        transferPets: journey.checkin.transferPets.filter((petIndex) => journey.pets.includes(petIndex)),
      };
    }
    if (index === '') draft.journeys.push(journey);
    else draft.journeys[index] = { ...previous, ...journey };
    return 'Journey saved.';
  };

  return (
    <SubCard>
      <Fields>
        <PetChecks
          name="pets"
          pets={caseItem.pets}
          indices={allPets}
          selected={form.pets}
          onToggle={(petIndex, on) => setForm((state) => ({ ...state, pets: toggleIn(state.pets, petIndex, on) }))}
        />
        {air ? (
          <>
            <fieldset className="sm:col-span-2">
              <legend className="text-sm font-semibold">Is the flight booked?</legend>
              <div className="mt-1.5 flex gap-5">
                {[['yes', 'Yes'], ['no', 'No']].map(([value, label]) => (
                  <label key={value} className="flex items-center gap-2 text-sm font-medium">
                    <input type="radio" name="booked" value={value} required checked={form.booked === value} onChange={() => updateBooked(value)} className="accent-brandd" />
                    {label}
                  </label>
                ))}
              </div>
            </fieldset>
            <TextInput label="Destination country code" maxLength={2} pattern="[A-Za-z]{2}" required value={form.country} onChange={set('country')} />
            <TextInput label="Destination city" required value={form.city} onChange={set('city')} />
            <ChoiceInput label="Origin airport code (UAE)" options={originAirports} required value={form.origin} onChange={set('origin')} />
            <TextInput label="Destination airport code" maxLength={3} pattern="[A-Za-z]{3}" required value={form.destination} onChange={set('destination')} />
            {!booked && <TextInput label="Planned travel month and year" type="month" required value={form.month} onChange={set('month')} />}
            {booked && (
              <>
                <fieldset className="sm:col-span-2 rounded-lg border border-line p-3">
                  <legend className="px-1 text-sm font-semibold">Flight legs</legend>
                  <div className="space-y-3">
                    {form.legs.map((leg, legIndex) => (
                      <section key={leg.id ?? `new-${legIndex}`} className="rounded-lg border border-line bg-white p-3">
                        <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
                          <h3 className="text-sm font-semibold">Flight leg {legIndex + 1}</h3>
                          <div className="flex gap-2">
                            <button
                              type="button"
                              disabled={legIndex === 0}
                              onClick={() => reorderLeg(legIndex, -1)}
                              className="rounded border border-line px-2 py-1 text-xs disabled:opacity-40"
                              aria-label={`Move flight leg ${legIndex + 1} up`}
                            >
                              Move up
                            </button>
                            <button
                              type="button"
                              disabled={legIndex === form.legs.length - 1}
                              onClick={() => reorderLeg(legIndex, 1)}
                              className="rounded border border-line px-2 py-1 text-xs disabled:opacity-40"
                              aria-label={`Move flight leg ${legIndex + 1} down`}
                            >
                              Move down
                            </button>
                            <button
                              type="button"
                              onClick={() => removeLeg(legIndex)}
                              className="rounded border border-line px-2 py-1 text-xs"
                              aria-label={`Remove flight leg ${legIndex + 1}`}
                            >
                              Remove
                            </button>
                          </div>
                        </div>
                        <div className="grid gap-3 sm:grid-cols-2">
                          <TextInput label="Flight number" maxLength={30} required value={leg.flight} onChange={(value) => updateLeg(legIndex, 'flight', value)} />
                          <TextInput label="Carrier name" maxLength={100} required value={leg.carrier} onChange={(value) => updateLeg(legIndex, 'carrier', value)} />
                          <TextInput label="Departure airport code" maxLength={3} required value={leg.from} onChange={(value) => updateLeg(legIndex, 'from', value)} />
                          <TextInput label="Arrival airport code" maxLength={3} required value={leg.to} onChange={(value) => updateLeg(legIndex, 'to', value)} />
                          <TextInput label="Scheduled departure (local)" type="datetime-local" required value={leg.depart} onChange={(value) => updateLeg(legIndex, 'depart', value)} />
                          <TextInput label="Scheduled arrival (local)" type="datetime-local" required value={leg.arrive} onChange={(value) => updateLeg(legIndex, 'arrive', value)} />
                        </div>
                      </section>
                    ))}
                  </div>
                  <button
                    type="button"
                    onClick={addLeg}
                    className="mt-3 w-full rounded-md border border-dashed border-line px-3 py-2 text-sm font-semibold hover:bg-stone-50"
                  >
                    + Add flight leg
                  </button>
                </fieldset>
                {['cargo', 'jet'].includes(caseItem.mode) && (
                  <TextInput label="Air waybill number (AWB)" maxLength={50} required={manifest} value={form.awb} onChange={set('awb')} />
                )}
                {['cabin', 'baggage'].includes(caseItem.mode) && (
                  <TextInput label="Passenger ticket number" maxLength={50} value={form.ticket} onChange={set('ticket')} />
                )}
                {manifest && <ChoiceInput label="Cargo flight type" options={['Commercial', 'NonCommercial']} value={form.cargoType} onChange={set('cargoType')} />}
              </>
            )}
          </>
        ) : (
          <>
            <TextInput label="Destination time zone" value={form.zone} onChange={set('zone')} />
            <TextInput label="Vehicle type" value={form.vehicle} onChange={set('vehicle')} />
            <TextInput label="Departure location" value={form.roadOrigin} onChange={set('roadOrigin')} />
            <TextInput label="Handover location" value={form.roadDestination} onChange={set('roadDestination')} />
            <TextInput label="Departure time (UAE local)" type="datetime-local" value={form.roadDepart} onChange={set('roadDepart')} />
            <TextInput label="Arrival time (destination local)" type="datetime-local" value={form.roadArrive} onChange={set('roadArrive')} />
          </>
        )}
      </Fields>
    </SubCard>
  );
}

export default function JourneyEditor({ caseItem, submitRef }) {
  const [index, setIndex] = useState(caseItem.journeys.length ? '0' : '');
  return (
    <>
      {caseItem.journeys.length > 0 && (
        <div className="flex flex-wrap gap-2" role="group" aria-label="Journeys">
          {caseItem.journeys.map((journey, journeyIndex) => (
            <SwitchButton key={journey.id} active={index === String(journeyIndex)} onClick={() => setIndex(String(journeyIndex))}>
              {journeyTitle(caseItem, journey, journeyIndex)}
            </SwitchButton>
          ))}
          <SwitchButton active={index === ''} onClick={() => setIndex('')}>+ Add journey</SwitchButton>
        </div>
      )}
      <JourneyForm key={index} caseItem={caseItem} index={index} submitRef={submitRef} />
    </>
  );
}
