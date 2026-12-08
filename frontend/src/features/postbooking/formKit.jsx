import { inputClass } from '../../components/ui/Field.jsx';

/* Small form primitives for the Post-Booking dialogs. They reuse the prototype's input styling. */

export const optionPair = (entry) => (Array.isArray(entry) ? entry : [entry, entry]);

export function Fields({ children, className = '' }) {
  return <div className={`grid gap-3 sm:grid-cols-2 ${className}`}>{children}</div>;
}

export function SubCard({ children, className = '', as: Tag = 'section' }) {
  return <Tag className={`rounded-lg border border-line bg-white p-3 ${className}`}>{children}</Tag>;
}

export function Callout({ children, warn = false, className = '', ...rest }) {
  return (
    <p {...rest} className={`rounded-lg px-3 py-2.5 text-sm ${warn ? 'bg-yellow-100 text-yellow-800' : 'bg-stone-100 text-ink'} ${className}`}>
      {children}
    </p>
  );
}

export function Muted({ children, className = '', ...rest }) {
  return <p {...rest} className={`text-sm text-mute ${className}`}>{children}</p>;
}

export function TextInput({ label, value, onChange, wide = false, type = 'text', onBlur, ...rest }) {
  return (
    <label className={`block min-w-0 text-xs font-medium text-mute ${wide ? 'sm:col-span-2' : ''}`}>
      {label}
      <input
        type={type}
        value={value ?? ''}
        onChange={(event) => onChange(event.target.value)}
        onBlur={onBlur}
        className={`${inputClass} mt-1`}
        {...rest}
      />
    </label>
  );
}

export function SelectInput({ label, value, onChange, options, wide = false, placeholder, ...rest }) {
  return (
    <label className={`block min-w-0 text-xs font-medium text-mute ${wide ? 'sm:col-span-2' : ''}`}>
      {label}
      <select value={value ?? ''} onChange={(event) => onChange(event.target.value)} className={`${inputClass} mt-1`} {...rest}>
        {placeholder !== undefined && <option value="">{placeholder}</option>}
        {options.map((entry) => {
          const [optionValue, text] = optionPair(entry);
          return <option key={optionValue} value={optionValue}>{text}</option>;
        })}
      </select>
    </label>
  );
}

/** Select with a leading "Select an option" row (the wireframe's `choices`). */
export const ChoiceInput = (props) => <SelectInput placeholder="Select an option" {...props} />;

export function TextArea({ label, value, onChange, wide = true, rows = 2, ...rest }) {
  return (
    <label className={`block min-w-0 text-xs font-medium text-mute ${wide ? 'sm:col-span-2' : ''}`}>
      {label}
      <textarea
        rows={rows}
        value={value ?? ''}
        onChange={(event) => onChange(event.target.value)}
        className={`${inputClass} mt-1`}
        {...rest}
      />
    </label>
  );
}

export function CheckBox({ label, checked, onChange, ...rest }) {
  return (
    <label className="flex items-center gap-2 text-sm font-medium">
      <input type="checkbox" checked={checked} onChange={(event) => onChange(event.target.checked)} className="accent-brandd" {...rest} />
      {label}
    </label>
  );
}

/** Checkbox row for choosing pets ("Pets" heading, one box per pet). */
export function PetChecks({ pets, indices, selected, onToggle, name }) {
  return (
    <div className="sm:col-span-2">
      <h3 className="text-sm font-semibold">Pets</h3>
      <div className="mt-1.5 flex flex-wrap gap-x-5 gap-y-2">
        {indices.map((i) => (
          <CheckBox key={i} name={name} label={pets[i].name || `Pet ${Number(i) + 1}`} checked={selected.includes(i)} onChange={(on) => onToggle(i, on)} />
        ))}
      </div>
    </div>
  );
}

export const toggleIn = (list, value, on) => (on ? [...new Set([...list, value])] : list.filter((item) => item !== value));

/** Small button used for the record / journey switchers; the active one is dark like the prototype's pills. */
export function SwitchButton({ active, children, ...rest }) {
  return (
    <button
      type="button"
      aria-pressed={active}
      className={`rounded-lg border px-3 py-1.5 text-sm font-semibold transition active:scale-95 ${active ? 'border-ink bg-ink text-white' : 'border-line bg-white hover:bg-stone-50'}`}
      {...rest}
    >
      {children}
    </button>
  );
}
