import AnimatedNumber from '../../components/ui/AnimatedNumber.jsx';
import Button from '../../components/ui/Button.jsx';
import Chip from '../../components/ui/Chip.jsx';
import { inputClass } from '../../components/ui/Field.jsx';
import Reveal from '../../components/ui/Reveal.jsx';
import { MODES, STAGES, STAGE_STYLE, TEAMS, assignmentFor, nextAction } from './model.js';

export const petNames = (caseItem) => caseItem.pets.map((pet, i) => pet.name || `Pet ${i + 1}`).join(', ');

function departuresWithinNextSevenDays(caseItem, now = new Date()) {
  const start = now.getTime();
  const end = start + 7 * 24 * 60 * 60 * 1000;
  return caseItem.journeys.some((journey) => journey.legs.some((leg) => {
    const departure = new Date(leg.depart).getTime();
    return Number.isFinite(departure) && departure >= start && departure < end;
  }));
}

export default function QueueView({ cases, catalogs, filters, onFilters, onOpen }) {
  const { search, stage, assignment, departuresNext7Days, planningList } = filters;
  const assignments = [...TEAMS, ...catalogs.staff.map((member) => member.FullName), 'Unassigned'];
  const query = search.trim().toLowerCase();
  const visible = cases.filter((item) => {
    const text = [item.id, item.pre, item.client[0], ...item.pets.map((p) => p.name)].join(' ').toLowerCase();
    const owners = assignmentFor(item);
    return text.includes(query)
      && (!stage || String(item.stage) === stage)
      && (!departuresNext7Days || departuresWithinNextSevenDays(item))
      && (!planningList || item.journeys.some((journey) => !journey.booked && journey.month))
      && (!assignment || (assignment === 'Unassigned' ? !owners.length : owners.includes(assignment)));
  });

  return (
    <section>
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h1 className="text-[clamp(1.75rem,4vw,2.5rem)] font-bold tracking-[-0.045em]">Post-Booking Work Queue</h1>
          <p className="text-sm text-mute">Review export cases, confirm down payments, and coordinate Operations.</p>
          {(departuresNext7Days || planningList) && (
            <p className="mt-2 text-sm font-medium text-brandd">
              {departuresNext7Days ? 'Showing cases with departures in the next 7 days.' : 'Showing journeys planned by month with no scheduled date.'}
              <button
                type="button"
                onClick={() => onFilters({ ...filters, departuresNext7Days: false, planningList: false })}
                className="ml-2 underline"
              >
                Clear filter
              </button>
            </p>
          )}
        </div>
      </div>

      <div className="mb-4 mt-5 grid grid-cols-2 gap-3 xl:grid-cols-4" aria-label="Filter by workflow stage">
        {STAGES.map((label, index) => {
          const pressed = stage === String(index);
          return (
            <Reveal key={label} delay={index * 0.05} className="h-full">
              <button
                type="button"
                aria-pressed={pressed}
                onClick={() => onFilters({ ...filters, stage: pressed ? '' : String(index) })}
                className={`h-full w-full rounded-xl border p-[19px] text-left transition hover:border-brand active:scale-[0.98] ${pressed ? 'border-brand bg-orange-50' : 'border-line bg-white'}`}
              >
                <span className="block text-sm font-medium text-mute">{label}</span>
                <span className="mt-1 block text-[1.55rem] font-bold">
                  <AnimatedNumber value={cases.filter((item) => item.stage === index).length} />
                </span>
              </button>
            </Reveal>
          );
        })}
      </div>

      <div className="mt-5 rounded-xl border border-line bg-white p-4 shadow-c">
        <div className="grid gap-3 md:grid-cols-[2fr_1fr_1fr]">
          <label className="block text-xs font-medium text-mute">
            Find a case
            <input
              type="search"
              value={search}
              onChange={(event) => onFilters({ ...filters, search: event.target.value })}
              placeholder="Case ID, client or pet name"
              className={`${inputClass} mt-1`}
            />
          </label>
          <label className="block text-xs font-medium text-mute">
            Stage
            <select value={stage} onChange={(event) => onFilters({ ...filters, stage: event.target.value })} className={`${inputClass} mt-1`}>
              <option value="">All stages</option>
              {STAGES.map((label, index) => <option key={label} value={index}>{label}</option>)}
            </select>
          </label>
          <label className="block text-xs font-medium text-mute">
            Assignment
            <select value={assignment} onChange={(event) => onFilters({ ...filters, assignment: event.target.value })} className={`${inputClass} mt-1`}>
              <option value="">All assignments</option>
              {[...new Set(assignments)].map((name) => <option key={name} value={name}>{name}</option>)}
            </select>
          </label>
        </div>

        <div className="mt-4 overflow-x-auto">
          <table className="w-full min-w-[820px] text-[0.9rem]">
            <thead className="bg-stone-50 text-left text-[0.85rem] text-mute">
              <tr>
                {['Case', 'Client', 'Pets', 'Travel mode', 'Status', 'Next step'].map((heading) => (
                  <th key={heading} scope="col" className="px-[10px] py-[12px] font-semibold">{heading}</th>
                ))}
              </tr>
            </thead>
            <tbody className="divide-y divide-line">
              {visible.map((item) => {
                const { label, department, detail } = nextAction(item);
                return (
                  <tr key={item.id} className="align-middle transition-colors hover:bg-stone-50">
                    <td className="px-[10px] py-[12px]">
                      <button type="button" aria-label={`Open case ${item.id}`} onClick={() => onOpen(item.id)} className="font-semibold text-brandd hover:underline">
                        {item.id}
                      </button>
                      <p className="text-xs text-mute">{item.pre}</p>
                    </td>
                    <td className="px-[10px] py-[12px]">{item.client[0]}</td>
                    <td className="px-[10px] py-[12px]">{petNames(item)}</td>
                    <td className="px-[10px] py-[12px] whitespace-nowrap">{MODES[item.mode]}</td>
                    <td className="px-[10px] py-[12px]"><Chip className={STAGE_STYLE[item.stage]}>{STAGES[item.stage]}</Chip></td>
                    <td className="px-[10px] py-[12px]">
                      <p>{label}</p>
                      <p className="text-xs text-mute">by {department}{detail ? ` · ${detail}` : ''}</p>
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
        {visible.length === 0 && <p className="py-6 text-center text-sm text-mute">No cases match these filters.</p>}
      </div>
    </section>
  );
}
