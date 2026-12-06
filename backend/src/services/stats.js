// Thống kê chi tiêu, tiêu thụ và đồ bỏ đi theo tuần, tháng.
import { config } from '../config.js';
import { query } from '../db/index.js';
import { readChoice } from '../lib/input.js';
import { today } from '../rules/expiry.js';
import { periodsUntil } from '../rules/periods.js';
import { toBase } from '../rules/units.js';
import * as catalog from './catalog.js';

/** App vẽ 5 kỳ; kỳ cũ nhất chỉ để so sánh. */
const COUNT = 6;

const LOCAL_DAY = (column) => `to_char(${column} AT TIME ZONE '${config.timezone}', 'YYYY-MM-DD')`;

export async function stats(household, params, on = today()) {
  const by = readChoice(params, 'by', ['week', 'month'], 'Chọn theo tuần hoặc theo tháng');
  const periods = periodsUntil(on, by, COUNT);
  const since = [household.id, periods[0].from];
  const bought = await query(
    `SELECT ${LOCAL_DAY('i.bought_at')} AS day, i.food_id AS "foodId", i.bought_quantity AS quantity, i.unit_id AS "unitId", i.price
       FROM shopping_items i JOIN shopping_lists l ON l.id = i.list_id
      WHERE l.household_id = $1 AND l.deleted_at IS NULL AND i.bought_at IS NOT NULL AND ${LOCAL_DAY('i.bought_at')} >= $2`, since);
  const out = await query(
    `SELECT ${LOCAL_DAY('happened_at')} AS day, food_id AS "foodId", quantity, unit_id AS "unitId", reason, expired
       FROM stock_history WHERE household_id = $1 AND ${LOCAL_DAY('happened_at')} >= $2`, since);
  const dishes = await query(
    `SELECT ${LOCAL_DAY('happened_at')} AS day, name, servings, expired
       FROM leftover_history WHERE household_id = $1 AND reason = 'discarded' AND ${LOCAL_DAY('happened_at')} >= $2`, since);
  const used = out.filter((r) => r.reason === 'used'), wasted = out.filter((r) => r.reason === 'discarded');
  const { units, categories, foods } = await catalog.forStats([...new Set([...bought, ...out].map((r) => r.foodId))]);
  const unitOf = new Map(units.map((u) => [u.id, u])), sum = amounts(units, unitOf);
  return {
    catalog: { units, categories, foods },
    periods: periods.map(({ from, to }) => {
      const inside = (rows) => rows.filter((r) => r.day >= from && r.day <= to);
      const buys = inside(bought);
      return {
        from,
        to,
        spent: buys.reduce((n, r) => n + (r.price ?? 0), 0),
        unpriced: buys.filter((r) => r.price === null).length,
        bought: grouped(buys, (r) => r.foodId).map((rows) => ({ foodId: rows[0].foodId, times: rows.length, spent: rows.reduce((n, r) => n + (r.price ?? 0), 0), amounts: sum(rows) }))
          .sort((a, b) => b.spent - a.spent || b.times - a.times || a.foodId - b.foodId),
        used: grouped(inside(used), (r) => r.foodId).map((rows) => ({ foodId: rows[0].foodId, times: rows.length, amounts: sum(rows) }))
          .sort((a, b) => b.times - a.times || a.foodId - b.foodId),
        // Quá hạn và chưa quá hạn mà vẫn bỏ là hai chuyện khác nhau nên không gộp.
        wasted: grouped(inside(wasted), (r) => `${r.foodId} ${r.expired}`).map((rows) => ({ foodId: rows[0].foodId, times: rows.length, expired: rows[0].expired, amounts: sum(rows) }))
          .sort((a, b) => b.expired - a.expired || b.times - a.times || a.foodId - b.foodId),
        wastedDishes: inside(dishes).map(({ name, servings, expired }) => ({ name, servings, expired })),
      };
    }),
  };
}

function grouped(rows, keyOf) {
  const out = new Map();
  for (const r of rows) out.set(keyOf(r), [...(out.get(keyOf(r)) ?? []), r]);
  return [...out.values()];
}

/** Cộng các lượng cùng món. "3 quả" giữ là quả, không đổi ra gam, vì người đọc nhớ theo quả. */
function amounts(units, unitOf) {
  const pick = (kind, factor) => units.find((u) => u.kind === kind && u.factor === factor);
  return (rows) => {
    const total = new Map();
    for (const r of rows) {
      const { quantity, base } = toBase(r.quantity, unitOf.get(r.unitId));
      total.set(base, (total.get(base) ?? 0) + quantity);
    }
    return [...total].map(([base, quantity]) => {
      const big = quantity >= 1000 && pick(base, 1000), unit = base.startsWith('unit:') ? unitOf.get(Number(base.slice(5))) : big || pick(base, 1);
      return { quantity: Math.round((quantity / (big ? 1000 : 1)) * 1000) / 1000, unitId: unit.id };
    });
  };
}
