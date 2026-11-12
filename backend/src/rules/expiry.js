// Hạn dùng (BR-04, BR-05, BR-09, BR-10). Ngày luôn là chuỗi 'YYYY-MM-DD'.
import { config } from '../config.js';

const DAY = 86_400_000;
const parse = (ymd) => {
  const t = /^\d{4}-\d{2}-\d{2}$/.test(ymd) ? Date.parse(`${ymd}T00:00:00Z`) : NaN;
  // Date.parse chấp nhận 30/2 ở vài môi trường: đổi ngược lại để chắc là ngày có thật.
  if (Number.isNaN(t) || new Date(t).toISOString().slice(0, 10) !== ymd) throw new RangeError(`Ngày không hợp lệ: ${ymd}`);
  return t;
};

export const isDate = (v) => {
  try {
    return typeof v === 'string' && parse(v) !== null;
  } catch {
    return false;
  }
};

export const addDays = (ymd, n) => new Date(parse(ymd) + n * DAY).toISOString().slice(0, 10);
export const daysBetween = (from, to) => Math.round((parse(to) - parse(from)) / DAY);

const dayFormat = new Intl.DateTimeFormat('en-CA', { timeZone: config.timezone, year: 'numeric', month: '2-digit', day: '2-digit' });
/** Hôm nay theo giờ Việt Nam, không theo giờ của máy chủ. */
export const today = (now = new Date()) => dayFormat.format(now);

const COLUMN = { cool: 'days_cool', freezer: 'days_freezer', pantry: 'days_pantry' };

/** Món có cần hạn không: cài đặt riêng của món được ưu tiên, không có thì theo loại (BR-10). */
export const needsExpiry = (food, category) => food.needs_expiry ?? category.needs_expiry;

/** Hạn gợi ý = ngày cất + số ngày bảo quản tại nơi cất (BR-09). Trả null khi không có gì để gợi ý. */
export function estimateExpiry(food, category, location, storedOn) {
  if (!COLUMN[location]) throw new RangeError(`Nơi cất không hợp lệ: ${location}`);
  if (!needsExpiry(food, category)) return null;
  const days = (food.own_days ? food : category)[COLUMN[location]];
  return days ? addDays(storedOn, days) : null;
}

/** 'none' | 'expired' | 'expiring' | 'fresh' (BR-04) */
export function expiryStatus(expiresOn, warnDays, on = today()) {
  if (!expiresOn) return 'none';
  const left = daysBetween(on, expiresOn);
  if (left < 0) return 'expired';
  return left <= warnDays ? 'expiring' : 'fresh';
}

/** Còn dùng được vào ngày `on` không, ví dụ ngày nấu (BR-05). Không ghi hạn thì luôn dùng được. */
export const usableOn = (expiresOn, on) => !expiresOn || daysBetween(on, expiresOn) >= 0;
