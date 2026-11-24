import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { query } from '../src/db/index.js';
import { addDays, today } from '../src/rules/expiry.js';
import { reminderOf } from '../src/rules/reminder.js';
import { startServer } from './support.js';

let s;
before(async () => {
  s = await startServer();
});
after(() => s.stop());

const cases = JSON.parse(fs.readFileSync(new URL('./reminder_cases.json', import.meta.url), 'utf8'));
for (const c of cases) {
  test(`lời nhắc: ${c.name}`, () => {
    const on = '2026-12-30'; // các ngày còn lại vắt qua cuối năm
    const items = c.items.map(([name, left]) => ({ name, expiresOn: left === null ? null : addDays(on, left) }));
    assert.deepEqual(reminderOf(items, c.warnDays, on), c.title && { title: c.title, body: c.body });
  });
}

const ask = async (who) => {
  const r = await s.call('POST', '/household/reminder', { token: who.token });
  assert.equal(r.status, 200, JSON.stringify(r.error));
  return r.data.reminder;
};
const foodId = async (name) => (await query('SELECT id FROM foods WHERE name = $1 AND household_id IS NULL', [name]))[0].id;
let keys = 0;
/** Cất một món rồi đặt hạn còn `left` ngày; trả về dòng trong tủ. */
const put = async (who, name, left) => {
  const id = await foodId(name);
  const { data } = await s.call('GET', '/household/data', { token: who.token });
  const food = data.catalog.foods.find((f) => f.id === id);
  const stored = await s.call('POST', '/household/fridge', { token: who.token, body: { requestId: `nhac-han-${++keys}`, items: [{ foodId: id, quantity: 2, unitId: food.unitId, location: 'cool' }] } });
  const item = stored.data.items.at(-1);
  return setExpiry(who, item, left);
};
const setExpiry = async (who, item, left) => {
  const r = await s.call('PUT', `/household/fridge/${item.id}`, {
    token: who.token,
    body: { version: item.version, quantity: item.quantity, unitId: item.unitId, location: item.location, expiresOn: left === null ? null : addDays(today(), left), estimated: false },
  });
  assert.equal(r.status, 200, JSON.stringify(r.error));
  return r.data.items.find((i) => i.id === item.id);
};

test('BR-11: mỗi người một lần mỗi ngày, hỏi cùng lúc từ hai điện thoại cũng vậy; người nhà vẫn được nhắc', async () => {
  const lan = await s.newHousehold();
  const minh = await s.joinHousehold(lan);
  await put(lan, 'Cà chua', 0);
  await put(lan, 'Trứng gà', 3);
  const both = await Promise.all([ask(lan), ask(lan)]);
  const want = { title: '2 món sắp hết hạn', body: 'Cà chua hết hạn hôm nay. Trứng gà còn 3 ngày.' };
  assert.deepEqual(both.filter(Boolean), [want]);
  assert.equal(await ask(lan), null);
  assert.deepEqual(await ask(minh), want);
  const [row] = await query('SELECT kind, for_date AS day, body FROM notifications WHERE user_id = $1', [lan.id]);
  assert.deepEqual(row, { kind: 'expiry', day: today(), body: `${want.title}\n${want.body}` });

  // Sang ngày mới lại được nhắc.
  await query('UPDATE notifications SET for_date = for_date - 1 WHERE user_id = $1', [lan.id]);
  assert.deepEqual(await ask(lan), want);
});

test('không có gì để nhắc thì không ghi, nên chưa mất lượt của ngày', async () => {
  const lan = await s.newHousehold();
  assert.equal(await ask(lan), null);
  let item = await put(lan, 'Cà chua', 4);
  assert.equal(await ask(lan), null);
  await s.call('PUT', '/household/warn-days', { token: lan.token, body: { warnDays: 4 } }); // chủ hộ đổi ngưỡng
  assert.equal((await ask(lan)).body, 'Cà chua còn 4 ngày.');
  // Lùi hạn 2 ngày: số lượng giữ nguyên.
  item = await setExpiry(lan, item, 6);
  assert.deepEqual([item.quantity, item.expiresOn], [2, addDays(today(), 6)]);
});

test('người nhà vừa dùng hết thì thôi nhắc; không thấy đồ của nhà khác', async () => {
  const lan = await s.newHousehold();
  const minh = await s.joinHousehold(lan);
  const other = await s.newHousehold('Nhà khác');
  const item = await put(lan, 'Cà chua', 1);
  assert.equal(await ask(other), null);
  const out = await s.call('POST', `/household/fridge/${item.id}/out`, { token: minh.token, body: { version: item.version, reason: 'used', quantity: item.quantity } });
  assert.equal(out.status, 200, JSON.stringify(out.error));
  assert.equal(await ask(lan), null);
});

test('chưa đăng nhập hoặc không còn trong nhà thì không hỏi được', async () => {
  assert.equal((await s.call('POST', '/household/reminder')).status, 401);
  const alone = await s.newUser('Hoa');
  const r = await s.call('POST', '/household/reminder', { token: alone.token });
  assert.deepEqual([r.status, r.error.code], [403, 'no_household']);
});
