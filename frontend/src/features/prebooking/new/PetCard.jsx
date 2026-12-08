import { useRef, useState } from 'react';
import Button from '../../../components/ui/Button.jsx';
import { Field, inputClass } from '../../../components/ui/Field.jsx';

const STATUSES = ['Unconfirmed', 'Pending', 'Completed'];
const normalize = (value) => value.trim().replace(/\s+/g, ' ').toLowerCase();

export default function PetCard({ index, pet, removable, error, catalog, breeds, onChange, onRemove }) {
  const [query, setQuery] = useState('');
  const picker = useRef(null);
  const petBreeds = Object.keys(breeds[pet.type] ?? {});
  const matches = catalog.filter((name) => normalize(name).includes(normalize(query)));
  const added = new Set(pet.vaccines.map((vaccine) => normalize(vaccine.name)));
  const typed = query.trim();

  const changeBreed = (breed) => {
    const defaults = breeds[pet.type]?.[breed] ?? [];
    const manual = pet.vaccines.filter((vaccine) => vaccine.manual);
    const defaultVaccines = defaults.map((name) => {
      const existing = pet.vaccines.find((vaccine) => normalize(vaccine.name) === normalize(name));
      return { name, status: existing?.status ?? 'Unconfirmed' };
    });
    onChange({
      breed,
      vaccines: [...defaultVaccines, ...manual.filter((vaccine) =>
        !defaultVaccines.some((entry) => normalize(entry.name) === normalize(vaccine.name)))],
    });
  };

  const addVaccine = (name) => {
    onChange({ vaccines: [...pet.vaccines, { name, status: 'Unconfirmed', manual: true }] });
    setQuery('');
    if (picker.current) picker.current.open = false;
  };

  return (
    <article className="booking-pet rounded-lg border border-line">
      <header className="booking-pet-header flex items-center justify-between gap-3 rounded-t-lg bg-stone-50 px-3 py-2">
        <h4 className="font-semibold">Pet {index + 1}{pet.name.trim() ? ` · ${pet.name.trim()}` : ''}</h4>
        {removable && (
          <Button type="button" className="min-h-8 px-2 py-1" onClick={onRemove} aria-label={`Remove Pet ${index + 1}`}>
            Remove
          </Button>
        )}
      </header>
      <div className="space-y-3 p-3">
        <div className="grid items-start gap-3 sm:grid-cols-2">
          <Field label="Pet name (optional)">
            <input
              maxLength={150}
              placeholder="e.g. Luna"
              className={`${inputClass} mt-1`}
              value={pet.name}
              onChange={(event) => onChange({ name: event.target.value })}
            />
          </Field>
          <Field label="Pet type" error={error}>
            <select
              required
              className={`${inputClass} mt-1`}
              value={pet.type}
              onChange={(event) => onChange({ type: event.target.value, breed: '', vaccines: [] })}
            >
              <option value="">Select pet type</option>
              <option value="Dog">Dog</option>
              <option value="Cat">Cat</option>
              <option value="Other">Other</option>
            </select>
          </Field>
          <Field className="sm:col-span-2" label="Breed (optional)">
            <select
              disabled={!petBreeds.length}
              className={`${inputClass} mt-1`}
              value={pet.breed}
              onChange={(event) => changeBreed(event.target.value)}
            >
              <option value="">
                {!pet.type ? 'Select pet type first' : petBreeds.length ? 'Select breed' : 'No breeds available'}
              </option>
              {petBreeds.map((breed) => <option key={breed} value={breed}>{breed}</option>)}
            </select>
          </Field>
        </div>

        <section className="booking-vaccine-section border-t border-line pt-3">
          <h4 className="font-semibold">Vaccination checklist</h4>
          <p className="mt-1 text-xs text-mute">
            {pet.breed && (breeds[pet.type]?.[pet.breed] ?? []).length
              ? 'Vaccination checklist for the selected breed.'
              : pet.breed
                ? 'This breed has no default checklist. Add vaccines individually.'
                : 'Select a breed for its checklist, or add vaccines individually.'}
          </p>
          {pet.vaccines.length > 0 && (
            <div className="mt-2 grid gap-2 sm:grid-cols-2">
              {pet.vaccines.map((vaccine, vaccineIndex) => (
                <label key={`${normalize(vaccine.name)}-${vaccineIndex}`} className="block text-xs font-medium text-mute">
                  {vaccine.name}
                  <select
                    aria-label={`${vaccine.name} status`}
                    className={`${inputClass} mt-1`}
                    value={vaccine.status}
                    onChange={(event) => onChange({
                      vaccines: pet.vaccines.map((entry, i) =>
                        i === vaccineIndex ? { ...entry, status: event.target.value } : entry),
                    })}
                  >
                    {STATUSES.map((status) => <option key={status} value={status}>{status}</option>)}
                  </select>
                </label>
              ))}
            </div>
          )}
          <details ref={picker} className="booking-picker mt-3">
            <summary className="cursor-pointer rounded-md border border-line px-3 py-2 text-sm font-semibold">
              Search or enter a vaccine name
            </summary>
            <div className="booking-picker-panel rounded-b-md border border-t-0 border-line p-3">
              <label className="block text-xs font-semibold text-ink">
                Vaccine name
                <input
                  type="search"
                  autoComplete="off"
                  maxLength={150}
                  placeholder="Search the catalog"
                  className={`${inputClass} mt-1`}
                  value={query}
                  onChange={(event) => setQuery(event.target.value)}
                />
              </label>
              <div className="mt-2 max-h-52 overflow-y-auto">
                {matches.map((name) => (
                  <button
                    key={name}
                    type="button"
                    disabled={added.has(normalize(name))}
                    onClick={() => addVaccine(name)}
                    className="block w-full rounded-md px-2 py-2 text-left text-sm hover:bg-orange-50 disabled:cursor-default disabled:text-mute"
                  >
                    {name}{added.has(normalize(name)) ? ' · Already added' : ''}
                  </button>
                ))}
                {typed && !catalog.some((name) => normalize(name) === normalize(typed)) && (
                  <button
                    type="button"
                    onClick={() => addVaccine(typed)}
                    className="block w-full rounded-md px-2 py-2 text-left text-sm hover:bg-orange-50"
                  >
                    Add "{typed}"
                  </button>
                )}
              </div>
            </div>
          </details>
        </section>
      </div>
    </article>
  );
}
