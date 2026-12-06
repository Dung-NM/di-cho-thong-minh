// Chia thời gian thành tuần (bắt đầu từ thứ hai) hoặc tháng để thống kê.
import { addDays } from './expiry.js';

/** [count] kỳ liền nhau, cũ trước mới sau, kỳ cuối chứa ngày [on]. */
export function periodsUntil(on, by, count) {
  const out = [];
  let to = by === 'week' ? addDays(on, 6 - ((new Date(`${on}T00:00:00Z`).getUTCDay() + 6) % 7)) : null;
  let [year, month] = on.split('-').map(Number);
  for (let i = 0; i < count; i++) {
    if (by === 'week') {
      out.unshift({ from: addDays(to, -6), to });
      to = addDays(to, -7);
    } else {
      const from = `${year}-${String(month).padStart(2, '0')}-01`;
      out.unshift({ from, to: new Date(Date.UTC(year, month, 0)).toISOString().slice(0, 10) });
      [year, month] = month === 1 ? [year - 1, 12] : [year, month - 1];
    }
  }
  return out;
}
