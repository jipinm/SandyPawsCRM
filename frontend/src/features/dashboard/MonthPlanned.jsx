import Reveal from '../../components/ui/Reveal.jsx';
import { MODES } from '../../data/reference.js';

export default function MonthPlanned({ items = [], onOpenCase, onViewPlanningList }) {
  return (
    <Reveal as="section" delay={0.08} className="mt-4 overflow-hidden rounded-xl border border-line bg-white">
      <div className="flex items-center justify-between px-5 py-3">
        <h2 className="font-semibold">Month Planned · Date TBD</h2>
        <button type="button" onClick={onViewPlanningList} className="text-xs font-semibold text-brandd hover:underline">
          View planning list
        </button>
      </div>
      <div className="overflow-x-auto">
        <table className="w-full min-w-[760px] text-sm">
          <thead className="text-left text-xs text-mute">
            <tr>
              <th className="px-5 py-2">Case</th>
              <th>Route</th>
              <th>Travel month</th>
              <th>Mode</th>
              <th className="pr-5">Owner</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-line">
            {items.map((item, i) => (
              <Reveal
                as="tr"
                key={item.PostBookingId}
                y={8}
                delay={i * 0.06}
                className="hover:bg-stone-50"
              >
                <td className="px-5 py-3 font-semibold">
                  <button type="button" onClick={() => onOpenCase(item.CaseRef)} className="text-left hover:text-brandd hover:underline">
                    {item.CaseRef} · {item.PetCount} pets
                  </button>
                </td>
                <td>{item.Route}</td>
                <td>{item.TravelMonthLabel} · Date TBD</td>
                <td>{MODES[item.TravelMode] ?? item.TravelMode}</td>
                <td className="pr-5">
                  <div className="flex items-center justify-between gap-2">
                    <span>Post-Booking</span>
                    <span className="text-mute">›</span>
                  </div>
                </td>
              </Reveal>
            ))}
          </tbody>
        </table>
      </div>
    </Reveal>
  );
}
