function parseOffset(value) {
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  if (trimmed === 'Z' || trimmed.toUpperCase() === 'UTC') return 0;
  const match = trimmed.match(/^([+-])(\d{2}):?(\d{2})$/);
  if (!match) return null;
  const minutes = Number(match[2]) * 60 + Number(match[3]);
  return match[1] === '-' ? -minutes : minutes;
}

function offsetFromEventAt(value) {
  if (typeof value !== 'string') return null;
  const match = value.match(/(Z|[+-]\d{2}:?\d{2})$/);
  return match ? parseOffset(match[1]) : null;
}

function timeParts(value) {
  if (value instanceof Date) {
    if (Number.isNaN(value.getTime())) return null;
    return [value.getUTCHours(), value.getUTCMinutes()];
  }
  if (typeof value !== 'string') return null;
  const match = value.trim().match(/(?:^|T)(\d{1,2}):(\d{2})(?::\d{2}(?:\.\d+)?)?/);
  if (!match) return null;
  const hours = Number(match[1]);
  const minutes = Number(match[2]);
  return hours < 24 && minutes < 60 ? [hours, minutes] : null;
}

function dateParts(value, offsetMinutes) {
  if (typeof value === 'string') {
    const match = value.match(/^(\d{4})-(\d{2})-(\d{2})(?:T(\d{2}):(\d{2}))?/);
    if (match) return match.slice(1, 4).map(Number);
  }
  if (value instanceof Date && !Number.isNaN(value.getTime())) {
    const date = offsetMinutes === null
      ? value
      : new Date(value.getTime() + offsetMinutes * 60_000);
    return offsetMinutes === null
      ? [date.getFullYear(), date.getMonth() + 1, date.getDate()]
      : [date.getUTCFullYear(), date.getUTCMonth() + 1, date.getUTCDate()];
  }
  if (typeof value === 'string') {
    const date = new Date(value);
    if (!Number.isNaN(date.getTime())) {
      const adjusted = offsetMinutes === null ? date : new Date(date.getTime() + offsetMinutes * 60_000);
      return offsetMinutes === null
        ? [adjusted.getFullYear(), adjusted.getMonth() + 1, adjusted.getDate()]
        : [adjusted.getUTCFullYear(), adjusted.getUTCMonth() + 1, adjusted.getUTCDate()];
    }
  }
  return null;
}

function formatOffset(minutes) {
  if (minutes === null) return 'Time zone unavailable';
  if (minutes === 0) return 'UTC';
  const sign = minutes < 0 ? '-' : '+';
  const absolute = Math.abs(minutes);
  const hours = String(Math.floor(absolute / 60)).padStart(2, '0');
  const remainder = String(absolute % 60).padStart(2, '0');
  return `UTC${sign}${hours}:${remainder}`;
}

function formatDay(parts) {
  if (!parts) return '';
  const date = new Date(Date.UTC(parts[0], parts[1] - 1, parts[2]));
  return date.toLocaleDateString('en-GB', {
    weekday: 'short',
    day: 'numeric',
    month: 'short',
    timeZone: 'UTC',
  });
}

export function localDateKey(value) {
  const parts = dateParts(value, null);
  if (!parts) return '';
  return parts.map((part, index) => String(part).padStart(index === 0 ? 4 : 2, '0')).join('-');
}

export function normalizeScheduleEvent(item) {
  const offset = parseOffset(item.UtcOffset) ?? offsetFromEventAt(item.EventAt);
  const parts = dateParts(item.EventAt, offset);
  const time = timeParts(item.LocalTime) ?? timeParts(item.EventAt);
  const dateKey = parts
    ? parts.map((part, index) => String(part).padStart(index === 0 ? 4 : 2, '0')).join('-')
    : '';

  return {
    time: time ? `${String(time[0]).padStart(2, '0')}:${String(time[1]).padStart(2, '0')}` : '—',
    zone: formatOffset(offset),
    day: formatDay(parts),
    dateKey,
    title: item.EventType || 'Scheduled event',
    detail: [item.CaseRef, item.Detail].filter(Boolean).join(' · '),
  };
}
