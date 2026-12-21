import type { RuntimeBindings } from '../../types.js';
import { runtimeValue } from '../../types.js';

type LocalParts = { date: Date; weekday: number; hour: number; minute: number };

function localParts(now: Date, timeZone: string): LocalParts {
  const parts = new Intl.DateTimeFormat('en-US', {
    timeZone, year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', hourCycle: 'h23',
  }).formatToParts(now);
  const part = (key: string) => Number(parts.find((p) => p.type === key)?.value);
  // Use UTC solely for calendar arithmetic on the campus-local date.
  const date = new Date(Date.UTC(part('year'), part('month') - 1, part('day')));
  return {
    date,
    weekday: date.getUTCDay(),
    hour: part('hour'),
    minute: part('minute'),
  };
}

function minutes(value: string, fallback: number): number {
  const match = /^(\d{1,2}):(\d{2})$/.exec(value);
  if (!match) return fallback;
  const hour = Number(match[1]);
  const minute = Number(match[2]);
  return hour >= 0 && hour < 24 && minute >= 0 && minute < 60
    ? hour * 60 + minute : fallback;
}

export function resolvePickupSchedule(now: Date, bindings: RuntimeBindings | undefined) {
  const timeZone = runtimeValue(bindings, 'SERVICE_TIME_ZONE') ?? 'Asia/Kolkata';
  const start = minutes(runtimeValue(bindings, 'SERVICE_START_LOCAL') ?? '09:00', 540);
  const end = minutes(runtimeValue(bindings, 'SERVICE_END_LOCAL') ?? '16:00', 960);
  const cutoff = minutes(runtimeValue(bindings, 'ORDER_CUTOFF_LOCAL') ?? '13:00', 780);
  const current = localParts(now, timeZone);
  const currentMinutes = current.hour * 60 + current.minute;
  const outsideWorkingDay = current.weekday === 0 || current.weekday === 6;
  const date = current.date;
  if (outsideWorkingDay || currentMinutes < start || currentMinutes >= cutoff || currentMinutes >= end) {
    do {
      date.setUTCDate(date.getUTCDate() + 1);
    } while (date.getUTCDay() === 0 || date.getUTCDay() === 6);
  }
  const pickupWeekday = date.getUTCDay();
  return {
    pickupDate: date.toISOString().slice(0, 10),
    pickupLocation: runtimeValue(bindings, 'PICKUP_LOCATION') ?? 'Main Canteen',
    pickupWindow: runtimeValue(bindings, 'PICKUP_WINDOW') ?? '13:00 - 13:30',
    pickupWeekday,
    scheduledForNextWorkingDay: pickupWeekday !== current.weekday,
  };
}
