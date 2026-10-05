import type { RuntimeBindings } from '../../types.js';
import { runtimeValue } from '../../types.js';

type LocalParts = { weekday: number; hour: number; minute: number };

function localParts(now: Date, timeZone: string): LocalParts {
  const parts = new Intl.DateTimeFormat('en-US', {
    timeZone, weekday: 'short', hour: '2-digit', minute: '2-digit', hourCycle: 'h23',
  }).formatToParts(now);
  const weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  return {
    weekday: weekdays.indexOf(parts.find((part) => part.type === 'weekday')?.value ?? 'Sun'),
    hour: Number(parts.find((part) => part.type === 'hour')?.value ?? 0),
    minute: Number(parts.find((part) => part.type === 'minute')?.value ?? 0),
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

function nextWorkingDay(weekday: number): number {
  let next = (weekday + 1) % 7;
  while (next === 0 || next === 6) next = (next + 1) % 7;
  return next;
}

export function resolvePickupSchedule(now: Date, bindings: RuntimeBindings | undefined) {
  const timeZone = runtimeValue(bindings, 'SERVICE_TIME_ZONE') ?? 'Asia/Kolkata';
  const start = minutes(runtimeValue(bindings, 'SERVICE_START_LOCAL') ?? '09:00', 540);
  const end = minutes(runtimeValue(bindings, 'SERVICE_END_LOCAL') ?? '16:00', 960);
  const cutoff = minutes(runtimeValue(bindings, 'ORDER_CUTOFF_LOCAL') ?? '13:00', 780);
  const current = localParts(now, timeZone);
  const currentMinutes = current.hour * 60 + current.minute;
  const outsideWorkingDay = current.weekday === 0 || current.weekday === 6;
  const pickupWeekday = outsideWorkingDay || currentMinutes < start || currentMinutes >= cutoff || currentMinutes >= end
    ? nextWorkingDay(current.weekday) : current.weekday;
  return {
    pickupLocation: runtimeValue(bindings, 'PICKUP_LOCATION') ?? 'Main Canteen',
    pickupWindow: runtimeValue(bindings, 'PICKUP_WINDOW') ?? '13:00 - 13:30',
    pickupWeekday,
    scheduledForNextWorkingDay: pickupWeekday !== current.weekday,
  };
}
