import { describe, expect, it } from 'vitest';
import { temporaryLegNumbers } from './flightLegOrder.js';

describe('temporaryLegNumbers', () => {
  it('avoids both stored and final leg numbers while staging a reorder', () => {
    expect(temporaryLegNumbers([1, 2], 2, 2)).toEqual([32767, 32766]);
  });

  it('finds available positive smallint slots when the maximum is occupied', () => {
    expect(temporaryLegNumbers([1, 2, 32767], 2, 2)).toEqual([32766, 32765]);
  });

  it('returns null when the final sequence leaves no staging slot', () => {
    expect(temporaryLegNumbers([], 32767, 1)).toBeNull();
  });
});
