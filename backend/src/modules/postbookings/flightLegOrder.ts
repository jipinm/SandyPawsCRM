export function temporaryLegNumbers(
  existingNumbers: number[],
  finalLegCount: number,
  count: number,
): number[] | null {
  const unavailable = new Set(existingNumbers);
  for (let number = 1; number <= finalLegCount; number += 1) unavailable.add(number);

  const available: number[] = [];
  for (let number = 32_767; number >= 1 && available.length < count; number -= 1) {
    if (!unavailable.has(number)) available.push(number);
  }
  return available.length === count ? available : null;
}
