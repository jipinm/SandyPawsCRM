export const inputClass =
  'mt-[5px] min-h-[42px] w-full rounded-md border border-line bg-white px-[10px] py-2 text-sm outline-none focus:border-brand focus:ring-2 focus:ring-brand/20';

export function Field({ label, error, className = 'block', children }) {
  return (
    <label className={`${className} min-w-0 text-[0.9rem] font-semibold text-ink`}>
      {label}
      {children}
      <FieldError message={error} />
    </label>
  );
}

export function FieldError({ message }) {
  return message ? <span className="text-xs text-red-700">{message}</span> : null;
}
