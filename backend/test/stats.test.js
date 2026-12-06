import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { query } from '../src/db/index.js';
import { addDays, today } from '../src/rules/expiry.js';
import { periodsUntil } from '../src/rules/periods.js';
import { startServer } from './support.js';

let s;
before(async () => {
  s = await startServer();
});
after(() => s.stop());

const ok = (r, status = 200) => {
  assert.equal(r.status, status, JSON.stringify(r.error));
  return r.data;
};

test('chia tuần từ thứ hai tới chủ nhật, chia tháng qua năm mới và tháng hai năm nhuận', () => {
  assert.deepEqual(periodsUntil('2026-12-27', 'week', 2), [{ from: '2026-12-14', to: '2026-12-20' }, { from: '2026-12-21', to: '2026-12-27' }]); // chủ nhật
  assert.deepEqual(periodsUntil('2026-12-28', 'week', 1), [{ from: '2026-12-28', to: '2027-01-03' }]); // thứ hai
  assert.deepEqual(periodsUntil('2028-03-31', 'month', 4).map((p) => p.to), ['2027-12-31', '2028-01-31', '2028-02-29', '2028-03-31']);
  assert.equal(periodsUntil('2028-03-31', 'month', 4)[0].from, '2027-12-01');
});

test('cộng tiền, lượng mua, lượng dùng, đồ bỏ đi vào đúng kỳ, theo giờ Việt Nam, chỉ của nhà mình', async () => {
  const lan = await s.newHousehold(), other = await s.newHousehold('Nhà khác');
  const get = async (who, by = 'month') => ok(await s.call('GET', `/household/stats?by=${by}`, { token: who.token }));
  const { catalog } = ok(await s.call('GET', '/household/data', { token: lan.token }));
  const food = (name) => catalog.foods.find((f) => f.name === name), unit = (name) => catalog.units.find((u) => u.name === name).id;
  const beef = food('Thịt bò thăn').id, egg = food('Trứng gà').id;

  const { listId } = ok(await s.call('POST', '/household/lists', { token: lan.token, body: { requestId: 'thong-ke-01', name: 'Chợ', startsOn: today(), endsOn: today() } }), 201);
  const home = (await query('SELECT household_id AS id FROM shopping_lists WHERE id = $1', [listId]))[0].id;
  const buy = (foodId, quantity, unitId, price, at) =>
    query('INSERT INTO shopping_items (list_id, food_id, quantity, unit_id, bought_quantity, price, bought_at, bought_key) VALUES ($1, $2, $3, $4, $3, $5, $6, $7)', [listId, foodId, quantity, unitId, price, at, `mua-${Math.random()}`]);
  const [before_, now] = periodsUntil(today(), 'month', 2);
  // 23 giờ 30 ngày cuối tháng trước và 0 giờ 30 ngày đầu tháng này, giờ Việt Nam: theo giờ quốc tế thì cùng một ngày.
  await buy(beef, 500, unit('g'), 150_000, `${before_.to} 23:30+07`);
  await buy(beef, 0.8, unit('kg'), 240_000, `${now.from} 00:30+07`);
  await buy(beef, 400, unit('g'), null, `${now.from} 09:00+07`);
  await buy(egg, 10, unit('quả'), 38_000, `${now.from} 09:00+07`);
  const out = (foodId, quantity, unitId, reason, expired) =>
    query('INSERT INTO stock_history (household_id, food_id, quantity, unit_id, reason, expired, happened_at) VALUES ($1, $2, $3, $4, $5, $6, $7)', [home, foodId, quantity, unitId, reason, expired, `${now.from} 18:00+07`]);
  await out(egg, 3, unit('quả'), 'used', false);
  await out(egg, 2, unit('quả'), 'used', false);
  await out(egg, 1, unit('quả'), 'discarded', false);
  await out(beef, 200, unit('g'), 'discarded', true);
  await query("INSERT INTO leftover_history (household_id, name, servings, reason, expired, happened_at) VALUES ($1, 'Canh chua', 2, 'discarded', TRUE, $2), ($1, 'Phở', 1, 'used', FALSE, $2)", [home, `${now.from} 19:00+07`]);

  const { periods, catalog: mine } = await get(lan);
  assert.equal(periods.length, 6);
  assert.deepEqual([periods[4].spent, periods[5].spent, periods[5].unpriced], [150_000, 278_000, 1]);
  assert.deepEqual(periods[5].bought, [
    { foodId: beef, times: 2, spent: 240_000, amounts: [{ quantity: 1.2, unitId: unit('kg') }] },
    { foodId: egg, times: 1, spent: 38_000, amounts: [{ quantity: 10, unitId: unit('quả') }] },
  ]);
  assert.deepEqual(periods[5].used, [{ foodId: egg, times: 2, amounts: [{ quantity: 5, unitId: unit('quả') }] }]);
  assert.deepEqual(periods[5].wasted.map((w) => [w.foodId, w.expired]), [[beef, true], [egg, false]]);
  assert.deepEqual(periods[5].wastedDishes, [{ name: 'Canh chua', servings: 2, expired: true }]);
  assert.deepEqual(mine.foods.map((f) => f.id).sort(), [beef, egg].sort());

  const none = await get(other, 'week');
  assert.equal(none.periods.at(-1).from <= today() && none.periods.at(-1).to >= today(), true);
  assert.equal(none.periods.at(-1).to, addDays(none.periods.at(-1).from, 6));
  assert.ok(none.periods.every((p) => p.spent === 0 && !p.bought.length && !p.used.length && !p.wasted.length && !p.wastedDishes.length));
  const bad = await s.call('GET', '/household/stats?by=year', { token: lan.token });
  assert.deepEqual([bad.status, bad.error.code], [400, 'invalid']);
});
