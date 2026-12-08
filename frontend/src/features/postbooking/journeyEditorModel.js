export function createFlightLeg(from = '', to = '') {
  return { flight: '', carrier: '', from, to, depart: '', arrive: '' };
}

export function moveFlightLeg(legs, index, direction) {
  const target = index + direction;
  if (target < 0 || target >= legs.length) return legs;
  const moved = [...legs];
  [moved[index], moved[target]] = [moved[target], moved[index]];
  return moved;
}

export function normalizeFlightLegs(legs) {
  return legs.map((leg) => ({
    ...(leg.id ? { id: leg.id } : {}),
    flight: (leg.flight ?? '').trim(),
    carrier: (leg.carrier ?? '').trim(),
    from: (leg.from ?? '').trim().toUpperCase(),
    to: (leg.to ?? '').trim().toUpperCase(),
    depart: (leg.depart ?? '').trim(),
    arrive: (leg.arrive ?? '').trim(),
  }));
}

export function validateFlightLegs(legs, origin, destination) {
  if (!legs.length) return 'Add at least one flight leg.';
  if (legs[0].from !== origin.toUpperCase()) return 'The first flight leg must start at the origin airport.';
  if (legs.at(-1).to !== destination.toUpperCase()) return 'The final flight leg must end at the destination airport.';

  for (let index = 0; index < legs.length; index += 1) {
    const leg = legs[index];
    if (!leg.flight || !leg.carrier || !leg.depart || !leg.arrive) {
      return `Complete all fields for flight leg ${index + 1}.`;
    }
    if (!/^[A-Z]{3}$/.test(leg.from) || !/^[A-Z]{3}$/.test(leg.to) || leg.from === leg.to) {
      return `Enter valid, different airport codes for flight leg ${index + 1}.`;
    }
    const departure = new Date(leg.depart);
    const arrival = new Date(leg.arrive);
    if (Number.isNaN(departure.getTime()) || Number.isNaN(arrival.getTime()) || arrival <= departure) {
      return `Scheduled arrival must be after departure for flight leg ${index + 1}.`;
    }
    const previous = legs[index - 1];
    if (previous && previous.to !== leg.from) {
      return `Flight leg ${index + 1} must depart from the previous leg's arrival airport.`;
    }
    if (previous && departure < new Date(previous.arrive)) {
      return `Flight leg ${index + 1} cannot depart before the previous leg arrives.`;
    }
  }
  return '';
}
