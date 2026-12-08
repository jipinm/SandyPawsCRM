export default function CloseButton({ onClick, disabled = false }) {
  return (
    <button type="button" onClick={onClick} disabled={disabled} className="text-2xl leading-none text-mute hover:text-ink disabled:cursor-not-allowed disabled:opacity-40" aria-label="Close">
      ×
    </button>
  );
}
