import AnimatedNumber from '../../components/ui/AnimatedNumber.jsx';
import Reveal from '../../components/ui/Reveal.jsx';

export default function StatTiles({ dashboard, onSelect }) {
  const tiles = dashboard?.tiles ?? {};
  const items = [
    { label: 'Pending Intake Review', value: tiles.PendingIntakeReview ?? 0, unit: 'Cases', target: { stage: '0' } },
    { label: 'Awaiting Down Payment', value: tiles.AwaitingDownPayment ?? 0, unit: 'Cases', target: { stage: '1' } },
    { label: 'Active Exports', value: tiles.ActiveExports ?? 0, unit: 'Cases', target: { stage: '2' } },
    { label: 'Departures in the Next 7 Days', value: tiles.DeparturesNextDays ?? 0, unit: 'Journeys', target: { departuresNext7Days: true } },
  ];
  return (
    <div className="mt-5 grid grid-cols-2 gap-3 xl:grid-cols-4">
      {items.map((tile, i) => (
        <Reveal key={tile.label} delay={i * 0.06}>
          <button
            type="button"
            onClick={() => onSelect(tile.target)}
            className="relative h-full min-h-[88px] w-full rounded-xl border border-line bg-white px-4 py-3 text-left transition hover:border-brand active:scale-[0.98]"
          >
            <p className="pr-5 text-xs font-bold text-ink">{tile.label}</p>
            <div className="mt-2 flex items-baseline gap-2">
              <p className="text-3xl font-bold leading-none">
                <AnimatedNumber value={tile.value} />
              </p>
              <p className="text-xs text-mute">{tile.unit}</p>
            </div>
            <span className="absolute right-3 top-3 text-mute">›</span>
          </button>
        </Reveal>
      ))}
    </div>
  );
}
