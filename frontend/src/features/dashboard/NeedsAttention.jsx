import Reveal from '../../components/ui/Reveal.jsx';
export default function NeedsAttention({ items = [], onOpen, onViewQueue }) {
  return (
    <Reveal as="section" delay={0.15} className="rounded-xl border border-line bg-white overflow-hidden">
      <div className="flex items-center justify-between px-5 py-3">
        <h2 className="font-semibold">Needs Attention</h2>
        <button type="button" onClick={onViewQueue} className="text-sm font-semibold text-brandd hover:underline">
          View queue
        </button>
      </div>
      <div className="overflow-x-auto">
        <table className="w-full text-sm min-w-[640px]">
          <thead className="text-left text-xs text-mute">
            <tr>
              <th className="px-5 py-2">Case / route</th>
              <th>Issue</th>
              <th>Next action</th>
              <th className="pr-5">Owner</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-line">
            {items.map((item, i) => {
              return (
                <Reveal
                  as="tr"
                  key={`${item.PostBookingId}-${item.IssueCode}`}
                  y={8}
                  delay={i * 0.04}
                  role="button"
                  tabIndex={0}
                  onClick={() => onOpen(item)}
                  onKeyDown={(event) => {
                    if (event.key === 'Enter' || event.key === ' ') {
                      event.preventDefault();
                      onOpen(item);
                    }
                  }}
                  className="cursor-pointer hover:bg-stone-50 transition-colors"
                >
                  <td className="px-5 py-3">
                    <p className="font-semibold">{item.CaseRef}</p>
                    <p className="text-xs text-mute">{item.Route}</p>
                  </td>
                  <td>
                    <p className="font-medium">{item.Issue}</p>
                    <p className="text-xs text-mute">{item.DetailAt ? new Date(item.DetailAt).toLocaleString() : ''}</p>
                  </td>
                  <td>{item.NextAction}</td>
                  <td className="pr-5">
                    <div className="flex items-center justify-between gap-2">
                      <span>{item.OwnerTeam}</span>
                      <span className="text-mute">›</span>
                    </div>
                  </td>
                </Reveal>
              );
            })}
          </tbody>
        </table>
      </div>
    </Reveal>
  );
}
