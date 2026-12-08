export const REVIEW = 0;
export const AWAIT_PAYMENT = 1;
export const ACTIVE = 2;
export const STAGES = ['Pending Review', 'Awaiting Down Payment from Customer', 'Operations Active'];
export const STAGE_STYLE = [
  'bg-yellow-100 text-yellow-800',
  'bg-orange-100 text-orange-800',
  'bg-green-100 text-green-800',
];

export const TEAMS = ['Post-Booking', 'Accounts', 'Information Gathering', 'Ground Logistics'];
const teamDepartments = {
  'Post-Booking': 'PostBooking',
  Accounts: 'Accounts',
  'Information Gathering': 'InformationGathering',
  'Ground Logistics': 'GroundLogistics',
};
export const departmentForTeam = (team) => teamDepartments[team] ?? team;
export const teamForDepartment = (department) =>
  Object.keys(teamDepartments).find((team) => teamDepartments[team] === department) ?? department;
export const MODES = {
  cabin: 'In-cabin',
  baggage: 'Excess baggage',
  cargo: 'Manifest cargo',
  jet: 'Private jet',
  land: 'Land transport',
};
export const MODULES = {
  payment: 'Down Payment Confirmation',
  journey: 'Journey & Itinerary',
  moccae: 'MOCCAE Inspection',
  checkin: 'Flight-Day Check-in & Transfer',
  receiver: 'Destination Receiver & Handover',
  tasks: 'Tasks & Assignments',
};

export const ANSWERS = [['', 'Unanswered'], ['Yes', 'Yes'], ['No', 'No']];

export const prettyTime = (value) => (value ? value.replace('T', ' ') : '');
export const audit = (record) => (record ? (record.by ? `${record.by} · ${record.at}` : record.at) : 'Pending');
export const modeLabel = (caseItem) => MODES[caseItem.mode];

export function journeyTitle(caseItem, journey, index) {
  const route = caseItem.mode === 'land'
    ? [journey.roadOrigin, journey.roadDestination]
    : [journey.origin, journey.destination];
  const parts = route.filter(Boolean);
  return `Journey ${index + 1}${parts.length ? ` · ${parts.join(' → ')}` : ''}`;
}

export const arrivalFor = (caseItem, journey) =>
  caseItem.mode === 'land' ? journey.roadArrive || '' : journey.arrival || journey.legs.at(-1)?.arrive || '';

export const moccaeUnlockField = (arrangement) => (arrangement === 'PRO Pickup' ? 'pickedUp' : 'arrived');

export function assignmentFor(item) {
  const active = item.tasks.filter((task) => !['Completed', 'Reassigned'].includes(task.status));
  if (item.stage === REVIEW) return active.length ? [...new Set(active.map((task) => task.team))] : ['Post-Booking'];
  if (item.stage === AWAIT_PAYMENT) return ['Accounts'];
  return [...new Set(active.flatMap((task) => [task.team, task.assigneeName].filter(Boolean)))];
}

export function nextAction(item) {
  const step = (label, department = 'Operations', detail = '') => ({ label, department, detail });
  if (item.stage === REVIEW) return step('Review intake');
  if (item.stage === AWAIT_PAYMENT) return step('Confirm down payment', 'Accounts');

  const land = item.mode === 'land';
  if (!item.journeys.length) return step('Book journey and confirm itinerary');
  if (land && item.journeys.some((journey) => !journey.roadDepart || !journey.roadArrive)) {
    return step('Schedule land transport', 'Ground Logistics');
  }
  if (!land && item.journeys.some((journey) => !journey.booked)) return step('Book journey and confirm itinerary');

  const scheduledVisit = item.visits.find((visit) => visit.appointment && visit.confirmation !== 'Declined');
  if (!scheduledVisit) return step('Schedule MOCCAE visit');
  const appointment = `Appointment: ${prettyTime(scheduledVisit.appointment)}`;
  if (scheduledVisit.confirmation !== 'Confirmed') return step('Confirm MOCCAE visit with client', 'Operations', appointment);
  const pickup = moccaeUnlockField(scheduledVisit.arrangement) === 'pickedUp';
  if (!scheduledVisit[moccaeUnlockField(scheduledVisit.arrangement)]) {
    return step(pickup ? 'Pick up pets for MOCCAE visit' : 'Attend MOCCAE visit', pickup ? 'Ground Logistics' : 'Operations', appointment);
  }
  const approved = new Set(item.visits.filter((visit) => visit.confirmation === 'Confirmed')
    .flatMap((visit) => Object.entries(visit.pets ?? {})
      .filter(([, outcome]) => outcome.approval === 'Approved')
      .map(([petId]) => petId)));
  if (item.journeys.some((journey) => journey.pets.some((petId) => !approved.has(petId)))) {
    const needsFollowUp = Object.values(scheduledVisit.pets ?? {}).some((outcome) => outcome.approval === 'Not approved');
    return step(needsFollowUp ? 'Follow up on MOCCAE approval' : 'Record MOCCAE inspection outcomes', 'Operations', appointment);
  }

  if (!land) {
    const incompleteCheckin = item.journeys.find(({ checkin }) =>
      !checkin || (item.mode === 'cargo' ? !checkin.cargoChoice : !checkin.assistance || !checkin.taxi));
    if (incompleteCheckin) return step('Set up flight-day check-in and transfer');
    if (item.journeys.some(({ checkin }) => checkin.confirmation !== 'Confirmed')) {
      return step('Confirm flight-day check-in with client');
    }
    if (item.journeys.some(({ checkin }) =>
      (checkin.taxi === 'Yes' || checkin.cargoChoice === 'SandyPaws pickup')
      && (!checkin.pickupAt || !checkin.pickup || (checkin.cargoChoice === 'SandyPaws pickup' && !checkin.task)))) {
      return step('Complete flight-day transfer arrangements', 'Ground Logistics');
    }
  }
  if (item.journeys.some(({ receiver }) => !receiver)) return step('Arrange destination pickup');
  if (item.journeys.some(({ receiver }) => receiver.choice === 'Agent pickup' && receiver.status !== 'Confirmed')) {
    return step('Confirm destination agent pickup');
  }
  const task = item.tasks.find((entry) => !['Completed', 'Reassigned'].includes(entry.status));
  return task ? step(task.type, task.team) : step('Verify destination handover');
}

export function workspaceModules(item) {
  const ready = item.stage === ACTIVE;
  return [
    ['payment', item.paid ? 'Confirmed' : 'Awaiting confirmation', item.stage === AWAIT_PAYMENT],
    ['journey', `${item.journeys.length} saved`, ready],
    ['moccae', `${item.visits.length} saved`, ready],
    ['checkin', item.mode === 'land' ? 'Air journeys only' : `${item.journeys.filter((j) => j.checkin).length} arranged`, ready && item.mode !== 'land' && !!item.journeys.length],
    ['receiver', `${item.journeys.filter((j) => j.receiver).length} arranged`, ready && !!item.journeys.length],
    ['tasks', `${item.tasks.filter((task) => task.status !== 'Reassigned').length} tasks`, ready],
  ];
}

export const operationsTasks = (caseItem, team) =>
  caseItem.tasks.filter((task) =>
    task.team === team && task.assignee && !['Completed', 'Reassigned'].includes(task.status),
  ).map((task) => [String(task.id), `${task.type} · ${task.assigneeName}`]);

export class FormError extends Error {}
export const fail = (message) => { throw new FormError(message); };
