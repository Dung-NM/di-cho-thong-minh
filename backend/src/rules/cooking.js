// Lấy nguyên liệu ra khỏi tủ khi nấu (FR-14, BR-02, BR-05). Hàm thuần, không đụng cơ sở dữ liệu.
import { usableOn } from './expiry.js';
import { baseOf, round3 } from './units.js';

/**
 * Chia một lượng cần lấy ra cho các lần cất của cùng một món, hết hạn trước lấy trước, đồ quá hạn thì không lấy.
 * lots: [{ id, quantity, unit, expiresOn }], unit của lots và của lượng cần là dòng trong bảng units.
 * Trả về { takes: [{ id, quantity, all }], short } — quantity theo đơn vị của từng lần cất, short là phần không đủ, theo đơn vị cần.
 */
export function takeFrom(lots, quantity, unit, conversions, on) {
  const want = baseOf(unit, conversions);
  let left = quantity * want.factor;
  const enough = Math.max(0.01, left * 0.001); // app làm tròn khi cộng nhiều lần cất nên có thể lệch rất nhỏ
  const takes = [];
  const usable = lots
    .map((l) => ({ ...l, ...baseOf(l.unit, conversions) }))
    .filter((l) => l.base === want.base && usableOn(l.expiresOn, on))
    .sort((a, b) => (a.expiresOn ?? '9999').localeCompare(b.expiresOn ?? '9999') || a.id - b.id);
  for (const l of usable) {
    if (left <= enough / 10) break;
    const has = l.quantity * l.factor, taken = Math.min(left, has);
    const all = round3((has - taken) / l.factor) <= 0;
    const amount = all ? l.quantity : round3(taken / l.factor);
    if (amount > 0) takes.push({ id: l.id, quantity: amount, all });
    left -= taken;
  }
  return { takes, short: left > enough ? round3(left / want.factor) : 0 };
}

/** Món đã nấu để được mấy ngày: ngăn mát 3 đến 4 ngày, ngăn đá 2 đến 6 tháng [VDH, Cold Food Storage Chart]; lấy đầu thấp. */
export const LEFTOVER_DAYS = { cool: 3, freezer: 60 };
