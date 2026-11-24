// Lời nhắc hết hạn (FR-09). App có bản giống hệt ở app/lib/data/reminder.dart để nhắc lúc mất mạng;
// cả hai cùng được kiểm bằng test/reminder_cases.json.
import { daysBetween, expiryStatus } from './expiry.js';

const MAX_NAMES = 12;
/** Tên đứng sau dấu phẩy thì viết thường, trừ tên viết hoa cả chữ như KFC. */
const midSentence = (name) => (/^\p{Lu}(\p{Ll}|$)/u.test(name) ? name[0].toLowerCase() + name.slice(1) : name);

/** `items` là [{ name, expiresOn }]. Trả { title, body } gộp mọi món sắp hết hạn, hoặc null khi không có món nào (BR-04, BR-10, BR-11). */
export function reminderOf(items, warnDays, on) {
  const due = items.filter((i) => expiryStatus(i.expiresOn, warnDays, on) === 'expiring').sort((a, b) => daysBetween(b.expiresOn, a.expiresOn));
  if (!due.length) return null;
  const days = new Map();
  for (const i of due.slice(0, MAX_NAMES)) {
    const left = daysBetween(on, i.expiresOn);
    const names = days.get(left) ?? days.set(left, new Map()).get(left);
    names.set(i.name, (names.get(i.name) ?? 0) + 1);
  }
  const parts = [...days].map(([left, names]) => {
    const list = [...names].map(([name, times], i) => (i ? midSentence(name) : name) + (times > 1 ? ` (${times} lần cất)` : '')).join(', ');
    return `${list} ${left ? `còn ${left} ngày` : 'hết hạn hôm nay'}.`;
  });
  if (due.length > MAX_NAMES) parts.push(`Và ${due.length - MAX_NAMES} món khác.`);
  return { title: `${due.length} món sắp hết hạn`, body: parts.join(' ') };
}
