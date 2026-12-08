import { findCountry, internationalNumber, nationalDigits } from './countries.js';
import { STATE_OPTIONS } from './states.js';

function checkPhone(iso, number) {
  if (!number.trim()) return 'Enter the mobile number';
  if (!/^[\d\s().-]+$/.test(number)) return 'Use digits only. Choose the country code from the list';
  const valid = nationalDigits(iso, number).length >= 4 && /^\+[1-9]\d{6,14}$/.test(internationalNumber(iso, number));
  return valid ? null : 'Enter a valid mobile number';
}

export function validateForm(form) {
  const errors = {};
  const { name, phoneCountry, phoneNumber, email, addressLine1, city, region, country } = form.newClient;

  if (!name.trim()) errors.name = 'Enter the client name';
  const phoneError = checkPhone(phoneCountry, phoneNumber);
  if (phoneError) errors.phone = phoneError;
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) errors.email = 'Enter a valid email';
  if (!addressLine1.trim()) errors.addressLine1 = 'Address line 1 is required';
  if (!city.trim()) errors.city = 'City is required';
  if (!findCountry(country)) errors.country = 'Choose a country from the list';

  if (region.trim() && !(STATE_OPTIONS[country] ?? []).some((state) => state.toLowerCase() === region.trim().toLowerCase())) {
    errors.region = 'Choose a state or province from the list';
  }
  if (!form.direction) errors.direction = 'Select a movement direction';
  if (!form.travelMode) errors.travelMode = 'Select a travel mode';
  form.pets.forEach((pet, index) => {
    if (!pet.type) errors[`pets.${index}.type`] = 'Select a pet type';
  });

  return errors;
}
