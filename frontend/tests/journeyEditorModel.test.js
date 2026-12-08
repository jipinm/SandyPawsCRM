import assert from 'node:assert/strict';
import test from 'node:test';
import {
  moveFlightLeg,
  normalizeFlightLegs,
  validateFlightLegs,
} from '../src/features/postbooking/journeyEditorModel.js';

const legs = [
  { id: 8, flight: 'QA101', carrier: 'Air One', from: 'DXB', to: 'DOH', depart: '2026-12-05T08:00', arrive: '2026-12-05T09:00' },
  { id: 9, flight: 'QA202', carrier: 'Air Two', from: 'DOH', to: 'LHR', depart: '2026-12-05T10:00', arrive: '2026-12-05T15:00' },
];

test('normalizes and preserves every ordered flight leg and database id', () => {
  assert.deepEqual(normalizeFlightLegs(legs), [
    { id: 8, flight: 'QA101', carrier: 'Air One', from: 'DXB', to: 'DOH', depart: '2026-12-05T08:00', arrive: '2026-12-05T09:00' },
    { id: 9, flight: 'QA202', carrier: 'Air Two', from: 'DOH', to: 'LHR', depart: '2026-12-05T10:00', arrive: '2026-12-05T15:00' },
  ]);
});

test('reorders flight legs without dropping their ids or field values', () => {
  const reordered = moveFlightLeg(legs, 1, -1);
  assert.deepEqual(reordered.map((leg) => leg.id), [9, 8]);
  assert.deepEqual(moveFlightLeg(legs, 0, -1), legs);
});

test('validates airport connections and chronological order across legs', () => {
  assert.equal(validateFlightLegs(legs, 'DXB', 'LHR'), '');
  assert.match(validateFlightLegs([legs[0], { ...legs[1], from: 'CDG' }], 'DXB', 'LHR'), /previous leg/);
  assert.match(validateFlightLegs([legs[0], { ...legs[1], depart: '2026-12-05T08:30' }], 'DXB', 'LHR'), /cannot depart/);
});
