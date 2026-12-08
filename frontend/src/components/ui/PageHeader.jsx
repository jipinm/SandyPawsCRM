import Button from './Button.jsx';

export default function PageHeader({ title, subtitle, onNew }) {
  return (
    <div className="flex flex-wrap items-end justify-between gap-3">
      <div>
        <h1 className="text-[clamp(1.75rem,4vw,2.5rem)] font-bold tracking-[-0.045em]">{title}</h1>
        <p className="text-sm text-mute">{subtitle}</p>
      </div>
      {onNew && <Button primary onClick={onNew}>+ New Pre-Booking</Button>}
    </div>
  );
}
