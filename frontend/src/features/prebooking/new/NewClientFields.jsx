import { useEffect, useState } from 'react';
import PhoneField from './PhoneField.jsx';
import { Field, inputClass } from '../../../components/ui/Field.jsx';
import { COUNTRIES } from './countries.js';
import { STATE_OPTIONS } from './states.js';

const countryName = (iso) => COUNTRIES.find((country) => country.iso === iso)?.name ?? '';
const countryIso = (name) =>
  COUNTRIES.find((country) => country.name.toLowerCase() === name.trim().toLowerCase())?.iso ?? '';

export default function NewClientFields({ values, errors, onChange }) {
  const [countryQuery, setCountryQuery] = useState(countryName(values.country));
  const states = STATE_OPTIONS[values.country] ?? [];

  useEffect(() => {
    if (values.country) setCountryQuery(countryName(values.country));
  }, [values.country]);

  const textField = (key, label, props) => (
    <Field label={label} error={errors[key]}>
      <input
        className={`${inputClass} mt-1`}
        value={values[key]}
        onChange={(e) => onChange({ [key]: e.target.value })}
        {...props}
      />
    </Field>
  );

  return (
    <section aria-labelledby="client-details-title" className="booking-section rounded-xl border border-line p-4">
      <h3 id="client-details-title" className="font-semibold">Client details</h3>
      <div className="mt-3 grid items-start gap-3 sm:grid-cols-2">
        {textField('name', 'Client name', { maxLength: 150, required: true })}
        <PhoneField
          country={values.phoneCountry}
          number={values.phoneNumber}
          onCountryChange={(phoneCountry) => onChange({ phoneCountry })}
          onNumberChange={(phoneNumber) => onChange({ phoneNumber })}
          error={errors.phone}
        />
        {textField('email', 'Email', { type: 'email', maxLength: 254, required: true })}
        {textField('addressLine1', 'Address line 1', { maxLength: 125, required: true })}
        {textField('addressLine2', 'Address line 2 (optional)', { maxLength: 125 })}
        {textField('city', 'City', { maxLength: 70, required: true })}
        <Field label="Emirate / State / Province (optional)" error={errors.region}>
          <input
            list="region-options"
            autoComplete="off"
            maxLength={70}
            className={`${inputClass} mt-1`}
            value={values.region}
            onChange={(e) => onChange({ region: e.target.value })}
            disabled={!states.length}
            placeholder={states.length ? 'Select a state or province' : 'Select a country first'}
          />
          <datalist id="region-options">
            {states.map((state) => <option key={state} value={state} />)}
          </datalist>
        </Field>
        {textField('postalCode', 'Postal code (optional)', { maxLength: 20 })}
        <Field label="Country" error={errors.country}>
          <input
            list="country-options"
            autoComplete="off"
            maxLength={60}
            className={`${inputClass} mt-1`}
            value={countryQuery}
            onChange={(e) => {
              const query = e.target.value;
              setCountryQuery(query);
              onChange({ country: countryIso(query), region: '' });
            }}
            required
            placeholder="Select country"
          />
          <datalist id="country-options">
            {COUNTRIES.map((country) => <option key={country.iso} value={country.name} />)}
          </datalist>
        </Field>
      </div>
    </section>
  );
}
