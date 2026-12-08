import test from 'node:test';
import assert from 'node:assert/strict';
import { findBreedId } from '../src/hooks/useBookingStore.js';

const breeds = [
  { BreedId: 7, PetType: 'Dog', BreedName: 'Labrador' },
  { BreedId: 8, PetType: 'Cat', BreedName: 'Siamese' },
];

test('findBreedId matches the selected breed regardless of pet-type casing', () => {
  assert.equal(findBreedId(breeds, { type: 'dog', breed: 'Labrador' }), 7);
  assert.equal(findBreedId(breeds, { type: 'Cat', breed: 'Siamese' }), 8);
});

test('findBreedId returns null when the selected breed is not in the live catalog', () => {
  assert.equal(findBreedId(breeds, { type: 'dog', breed: 'Unknown' }), null);
});
