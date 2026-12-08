import { useRef } from 'react';
import Button from '../../../components/ui/Button.jsx';
import PetCard from './PetCard.jsx';

const petCount = (count) => `${count} ${count === 1 ? 'pet' : 'pets'}`;

export default function PetsStep({ form, update, errors, catalog }) {
  const { pets } = form;
  const nextKey = useRef(Math.max(0, ...pets.map((pet) => pet.key ?? 0)) + 1);
  const vaccines = catalog.vaccines.map((vaccine) => vaccine.VaccineName);
  const breedVaccines = new Map();
  for (const entry of catalog.breedVaccines) {
    if (!breedVaccines.has(entry.BreedId)) breedVaccines.set(entry.BreedId, []);
    breedVaccines.get(entry.BreedId).push(entry.VaccineName);
  }
  const breeds = {};
  for (const breed of catalog.breeds) {
    const type = String(breed.PetType);
    const typeKey = type.charAt(0).toUpperCase() + type.slice(1).toLowerCase();
    breeds[typeKey] ??= {};
    breeds[typeKey][breed.BreedName] = breedVaccines.get(breed.BreedId) ?? [];
  }

  const add = () => update({ pets: [...pets, { name: '', type: '', breed: '', vaccines: [], key: nextKey.current++ }] });
  const change = (index, changes) => update({ pets: pets.map((pet, i) => (i === index ? { ...pet, ...changes } : pet)) });
  const remove = (index) => update({ pets: pets.filter((_, i) => i !== index) });

  return (
    <section aria-labelledby="pets-title" className="booking-section rounded-xl border border-line p-4">
      <div className="flex items-center justify-between gap-3">
        <h3 id="pets-title" className="font-semibold">Pets travelling</h3>
        <span className="text-xs text-mute" aria-live="polite">{petCount(pets.length)}</span>
      </div>
      <div className="mt-3 space-y-3">
        {pets.map((pet, index) => (
          <PetCard
            key={pet.key ?? index}
            index={index}
            pet={pet}
            removable={pets.length > 1}
            error={errors[`pets.${index}.type`]}
            catalog={vaccines}
            breeds={breeds}
            onChange={(changes) => change(index, changes)}
            onRemove={() => remove(index)}
          />
        ))}
      </div>
      <Button className="mt-3 w-full border-dashed" onClick={add}>+ Add another pet</Button>
    </section>
  );
}
