import assert from 'node:assert/strict';
import test from 'node:test';
import { normalizeScheduleEvent } from '../src/features/dashboard/scheduleModel.js';

test('normalizes SQL time Date values and renders zero offset as UTC', () => {
  const event = normalizeScheduleEvent({
    EventAt: '2026-12-05T04:30:00.000Z',
    LocalTime: new Date('1970-01-01T04:30:00.000Z'),
    UtcOffset: '+00:00',
    EventType: 'Flight departure',
    CaseRef: 'SP-0001',
  });

  assert.equal(event.time, '04:30');
  assert.equal(event.zone, 'UTC');
  assert.equal(event.dateKey, '2026-12-05');
  assert.equal(event.day, 'Sat 5 Dec');
});

test('accepts time-only strings and keeps the supplied local offset', () => {
  const event = normalizeScheduleEvent({
    EventAt: '2026-12-05T10:30:00+04:00',
    LocalTime: '10:30:00',
    UtcOffset: '+04:00',
  });

  assert.equal(event.time, '10:30');
  assert.equal(event.zone, 'UTC+04:00');
  assert.equal(event.dateKey, '2026-12-05');
});

test('uses a safe display fallback for missing or invalid event times', () => {
  const event = normalizeScheduleEvent({
    EventAt: 'not-a-date',
    LocalTime: 'not-a-time',
  });

  assert.equal(event.time, '—');
  assert.equal(event.zone, 'Time zone unavailable');
  assert.equal(event.day, '');
});
