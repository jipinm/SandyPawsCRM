import StatTiles from './StatTiles.jsx';
import NeedsAttention from './NeedsAttention.jsx';
import Schedule from './Schedule.jsx';
import MonthPlanned from './MonthPlanned.jsx';

export default function Dashboard({ bookings, dashboard, onOpen, onNew, onNavigate }) {
  return (
    <div>
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h1 className="text-[clamp(1.75rem,4vw,2.5rem)] font-bold tracking-[-0.045em]">Dashboard</h1>
          <p className="text-sm text-mute">{new Date().toLocaleDateString('en-GB', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' })}</p>
        </div>
        <div className="flex items-center gap-3">
          <label className="sr-only" htmlFor="dashboard-operations">Operations scope</label>
          <select
            id="dashboard-operations"
            className="min-h-[40px] rounded-md border border-line bg-white px-3 text-xs font-semibold"
            defaultValue="All Operations"
          >
            <option>All Operations</option>
          </select>
          <button type="button" onClick={onNew} className="min-h-[40px] rounded-md bg-brandd px-4 py-2 text-sm font-semibold text-white">
            + New Pre-Booking
          </button>
        </div>
      </div>
      <StatTiles
        dashboard={dashboard}
        onSelect={(target) => onNavigate('post', '', target)}
      />
      <div className="mt-4 grid items-stretch gap-4 lg:grid-cols-[minmax(0,2fr)_minmax(260px,1fr)]">
        <NeedsAttention
          items={dashboard.needsAttention}
          onOpen={(item) => onNavigate('post', '', {
            caseId: item.CaseRef,
            module: ({
              CargoPickupUnassigned: 'tasks',
              MoccaeApprovalPending: 'moccae',
              FlightDelayed: 'journey',
              ConnectingFlightDelayed: 'journey',
              AgentPickupUnconfirmed: 'receiver',
              DownPaymentPending: 'payment',
              NewIntakeSubmitted: 'approval',
            })[item.IssueCode],
          })}
          onViewQueue={() => onNavigate('post', '')}
        />
        <Schedule
          items={dashboard.todayUpcoming}
          onOpenCase={(caseRef) => onNavigate('post', '', { caseId: caseRef })}
        />
      </div>
      <MonthPlanned
        items={dashboard.monthPlanned}
        onOpenCase={(caseRef) => onNavigate('post', '', { caseId: caseRef })}
        onViewPlanningList={() => onNavigate('post', '', { planningList: true })}
      />
    </div>
  );
}
