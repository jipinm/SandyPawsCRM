import { Field, inputClass } from '../../../components/ui/Field.jsx';
import { MODES } from '../../../data/reference.js';

export default function RequestStep({ form, update, errors }) {
  return (
    <section aria-labelledby="travel-details-title" className="booking-section rounded-xl border border-line p-4">
      <h3 id="travel-details-title" className="font-semibold">Travel details</h3>
      <div className="mt-3 grid gap-3 sm:grid-cols-2">
        <Field label="Movement direction" error={errors.direction}>
          <select
            required
            className={`${inputClass} mt-1`}
            value={form.direction}
            onChange={(e) => update({ direction: e.target.value })}
          >
            <option value="">Select direction</option>
            <option value="Import">Import</option>
            <option value="Export">Export</option>
          </select>
        </Field>
        <Field label="Travel mode" error={errors.travelMode}>
          <select
            required
            className={`${inputClass} mt-1`}
            value={form.travelMode}
            onChange={(e) => update({ travelMode: e.target.value })}
          >
            <option value="">Select mode</option>
            {Object.entries(MODES).map(([value, label]) => (
              <option key={value} value={value}>{label}</option>
            ))}
          </select>
        </Field>
        <Field className="sm:col-span-2" label="Travel preferences (optional)">
          <textarea
            rows="2"
            maxLength={1000}
            className={`${inputClass} mt-1`}
            value={form.prefs}
            onChange={(e) => update({ prefs: e.target.value })}
          />
        </Field>
      </div>
    </section>
  );
}
