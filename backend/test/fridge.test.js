import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { one, query } from '../src/db/index.js';
import { addDays, today } from '../src/rules/expiry.js';
import { startServer } from './support.js';

let s, lan, minh, homeB;
const ok = (r, status = 200) => {
  assert.equal(r.status, status, JSON.stringify(r));
  return r.data;
};
const expectError = (r, status, code, field) => {
  assert.equal(r.status, status, JSON.stringify(r));
  assert.equal(r.error.code, code);
  if (field !== undefined) assert.equal(r.error.field, field);
};
const as = (user) => (method, path, body) => s.call(method, path, { token: user.token, body });
const F = '/household/fridge';
const fridge = async (user) => ok(await as(user)('GET', '/household/data'));
let keys = 0;
const newKey = () => `lan-gui-${++keys}`;
const store = (user, items, requestId = newKey()) => as(user)('POST', F, { requestId, items });
const byName = (rows, name) => rows.find((x) => x.name === name);

/** Một nhà mới cho từng bài, để số đếm không lẫn vào nhau. */
async function home() {
  const user = await s.newHousehold('Nhà thử');
  const { catalog } = await fridge(user);
  const line = (name, quantity, unit, location) => ({ foodId: byName(catalog.foods, name).id, quantity, unitId: byName(catalog.units, unit).id, location });
  const put = async (name, quantity, unit, location) => ok(await store(user, [line(name, quantity, unit, location)]), 201).items.at(-1);
  const save = (item, change = {}) => as(user)('PUT', `${F}/${item.id}`, { ...item, ...change });
  const out = (item, reason = 'used', who = user) => as(who)('POST', `${F}/${item.id}/out`, { reason, version: item.version });
  return { user, catalog, line, put, save, out, call: as(user) };
}

before(async () => {
  s = await startServer();
  lan = await s.newHousehold('Nhà A');
  minh = await s.joinHousehold(lan, 'Minh');
  homeB = await s.newHousehold('Nhà B');
});
after(() => s.stop());

test('nhà mới: tủ trống, chưa có món quen, có 12 món thông dụng', async () => {
  const { user, catalog } = await home();
  const f = await fridge(user);
  assert.deepEqual([f.items, f.usual, f.common.length], [[], [], 12]);
  assert.equal(catalog.foods.find((x) => x.id === f.common[0]).name, 'Trứng gà');
});

test('FR-21: thịt ngăn mát 3 ngày, cất hôm nay, không nhập hạn thì hạn là 3 ngày sau, ước tính', async () => {
  const { put } = await home();
  const meat = await put('Thịt bò thăn', 500, 'g', 'cool');
  assert.deepEqual([meat.expiresOn, meat.estimated, meat.storedOn, meat.version], [addDays(today(), 3), true, today(), 1]);
  assert.equal((await put('Thịt bò thăn', 500, 'g', 'freezer')).expiresOn, addDays(today(), 120));
});

test('FR-21, BR-10: muối để trống hạn được; món không có số gợi ý thì không đoán', async () => {
  const { put } = await home();
  for (const [name, unit, place] of [['Muối i-ốt', 'gói', 'pantry'], ['Trứng gà', 'quả', 'pantry']]) {
    const x = await put(name, 1, unit, place);
    assert.deepEqual([x.expiresOn, x.estimated], [null, false], name);
  }
});

test('FR-20: chọn 5 món từng mua rồi cất một lần, đúng số lượng, đơn vị, nơi cất của lần trước', async () => {
  const { user, line } = await home();
  const five = [line('Thịt bò thăn', 700, 'g', 'freezer'), line('Trứng gà', 10, 'quả', 'cool'), line('Hành tây', 3, 'củ', 'pantry'), line('Gạo ST25', 5, 'kg', 'pantry'), line('Sữa tươi không đường', 2, 'hộp', 'cool')];
  ok(await store(user, five), 201);
  const { usual } = await fridge(user);
  const pick = ({ foodId, quantity, unitId, location }) => ({ foodId, quantity, unitId, location });
  const f = ok(await store(user, usual), 201);
  assert.equal(f.items.length, 10, 'mỗi lần cất là dòng riêng');
  const sort = (a, b) => a.foodId - b.foodId;
  assert.deepEqual(f.items.slice(5).map(pick).sort(sort), five.toSorted(sort));
});

test('món hay cất đứng trước, lần sau điền theo lần gần nhất', async () => {
  const { user, line, put } = await home();
  await put('Trứng gà', 10, 'quả', 'cool');
  await put('Cà chua', 500, 'g', 'cool');
  await put('Cà chua', 300, 'g', 'pantry');
  const { usual } = await fridge(user);
  assert.deepEqual(usual, [line('Cà chua', 300, 'g', 'pantry'), line('Trứng gà', 10, 'quả', 'cool')]);
});

test('vừa cất xong mà đổi nơi cất thì lần sau điền nơi mới; dùng bớt thì không đổi số quen', async () => {
  const { user, line, put, save } = await home();
  let egg = await put('Trứng gà', 10, 'quả', 'cool');
  egg = ok(await save(egg, { location: 'pantry', expiresOn: null, estimated: false })).items[0];
  ok(await save(egg, { quantity: 4 }));
  assert.deepEqual((await fridge(user)).usual, [line('Trứng gà', 10, 'quả', 'pantry')]);
  const meat = await put('Thịt bò thăn', 500, 'g', 'cool');
  await query("UPDATE fridge_items SET created_at = now() - INTERVAL '2 days' WHERE id = $1", [meat.id]);
  ok(await save(meat, { location: 'freezer' }));
  assert.equal((await fridge(user)).usual.find((u) => u.foodId === meat.foodId).location, 'cool', 'hôm sau mới chuyển ngăn thì không phải sửa lần cất');
});

test('gửi lại đúng lần đó thì không cất hai lần, kể cả gửi song song', async () => {
  const { user, line } = await home();
  const items = [line('Trứng gà', 10, 'quả', 'cool')], key = newKey();
  const all = await Promise.all([store(user, items, key), store(user, items, key)]);
  for (const r of [...all, await store(user, items, key)]) assert.equal(ok(r, 201).items.length, 1);
  ok(await store(user, items), 201);
  const f = await fridge(user);
  assert.equal(f.items.length, 2);
  assert.equal((await one('SELECT times FROM household_usuals WHERE food_id = $1 AND household_id = (SELECT household_id FROM household_members WHERE user_id = $2)', [items[0].foodId, user.id])).times, 2);
});

test('có một món sai thì không cất món nào, và gửi lại sau khi sửa vẫn được', async () => {
  const { user, line, catalog } = await home();
  const good = line('Trứng gà', 10, 'quả', 'cool'), key = newKey();
  const bad = [[{ ...good, quantity: 0 }, 400, 'invalid'], [{ ...good, quantity: -2 }, 400, 'invalid'], [{ ...good, quantity: 0.0001 }, 400, 'invalid'], [{ ...good, quantity: '5' }, 400, 'invalid'], [{ ...good, quantity: 1e9 }, 400, 'invalid'],
    [{ ...good, unitId: 9999 }, 400, 'invalid'], [{ ...good, location: 'gầm giường' }, 400, 'invalid'], [{ ...good, foodId: 9999 }, 409, 'food_gone'], [null, 409, 'food_gone']];
  for (const [line, status, code] of bad) expectError(await store(user, [good, line], key), status, code);
  expectError(await store(user, [], key), 400, 'invalid', 'items');
  expectError(await store(user, Array(101).fill(good), key), 400, 'invalid', 'items');
  expectError(await store(user, [good], 'x'), 400, 'invalid', 'requestId');
  assert.equal((await fridge(user)).items.length, 0);
  assert.equal(ok(await store(user, [good], key), 201).items.length, 1);
  assert.ok(catalog.foods.length >= 32);
});

test('FR-07: sửa số lượng, đơn vị, nơi cất, hạn dùng', async () => {
  const { catalog, put, save } = await home();
  let x = await put('Thịt bò thăn', 500, 'g', 'cool');
  const kg = byName(catalog.units, 'kg').id;
  x = ok(await save(x, { quantity: 0.25, unitId: kg, location: 'freezer', expiresOn: '2027-02-03', estimated: false })).items[0];
  assert.deepEqual([x.quantity, x.unitId, x.location, x.expiresOn, x.estimated, x.version], [0.25, kg, 'freezer', '2027-02-03', false, 2]);
  x = ok(await save(x, { expiresOn: null })).items[0];
  assert.deepEqual([x.expiresOn, x.estimated], [null, false]);
  for (const [change, field] of [[{ quantity: 0 }, 'quantity'], [{ unitId: 0 }, 'unitId'], [{ location: '' }, 'location'], [{ expiresOn: '2027-02-30' }, 'expiresOn'], [{ expiresOn: 'mai' }, 'expiresOn'], [{ expiresOn: '1999-01-01' }, 'expiresOn'], [{ expiresOn: '2027-02-03', estimated: 1 }, 'estimated']]) {
    expectError(await save(x, change), 400, 'invalid', field);
  }
});

test('BR-09: đổi nơi cất thì ngày cất tính lại từ hôm nay, sửa thứ khác thì không', async () => {
  const { user, put, save } = await home();
  let x = await put('Thịt bò thăn', 500, 'g', 'cool');
  await query('UPDATE fridge_items SET stored_on = $2 WHERE id = $1', [x.id, addDays(today(), -2)]);
  x = ok(await save(x, { quantity: 100 })).items[0];
  assert.equal(x.storedOn, addDays(today(), -2));
  assert.equal(ok(await save(x, { location: 'freezer' })).items[0].storedOn, today());
  assert.equal((await fridge(user)).items.length, 1);
});

test('hai người cùng sửa: người lưu sau bị báo, số của người trước còn nguyên', async () => {
  const { catalog } = await fridge(lan);
  const line = { foodId: byName(catalog.foods, 'Gừng').id, quantity: 300, unitId: byName(catalog.units, 'g').id, location: 'cool' };
  const x = ok(await store(lan, [line]), 201).items.at(-1);
  const save = (who, change) => as(who)('PUT', `${F}/${x.id}`, { ...x, ...change });
  const two = await Promise.all([save(lan, { quantity: 200 }), save(minh, { quantity: 100 })]);
  assert.deepEqual(two.map((r) => r.status).sort(), [200, 409]);
  const won = two[0].status === 200 ? 200 : 100;
  expectError(two.find((r) => r.status === 409), 409, 'changed');
  const now = (await fridge(minh)).items.find((i) => i.id === x.id);
  assert.deepEqual([now.quantity, now.version], [won, 2]);
  ok(await save(lan, { quantity: won }), 200); // gửi lại đúng lần đã lưu
  expectError(await as(minh)('POST', `${F}/${x.id}/out`, { reason: 'used', version: 1 }), 409, 'changed');
  ok(await as(minh)('POST', `${F}/${x.id}/out`, { reason: 'used', version: 2 }));
  expectError(await save(lan, { quantity: 50 }), 404, 'item_gone');
  expectError(await as(lan)('POST', `${F}/${x.id}/out`, { reason: 'used', version: 2 }), 404, 'item_gone');
});

test('FR-07: bỏ đi rồi hoàn tác thì món về đúng như cũ, lịch sử không ghi lần đó', async () => {
  const { user, put, save, out, call } = await home();
  let x = await put('Thịt bò thăn', 500, 'g', 'cool');
  x = ok(await save(x, { quantity: 123.5, expiresOn: '2027-03-04', estimated: false })).items[0];
  const history = () => query('SELECT reason, quantity, user_id FROM stock_history WHERE food_id = $1 AND user_id = $2', [x.foodId, user.id]);
  const r = ok(await out(x, 'discarded'));
  assert.equal(r.items.length, 0);
  assert.deepEqual(await history(), [{ reason: 'discarded', quantity: 123.5, user_id: user.id }]);
  assert.deepEqual(ok(await call('POST', `${F}/undo/${r.undoId}`)).items, [x]);
  assert.deepEqual(await history(), []);
  expectError(await call('POST', `${F}/undo/${r.undoId}`), 404, 'undo_gone');
  assert.equal(ok(await out(x)).items.length, 0);
  assert.equal((await history())[0].reason, 'used');
  assert.equal((await put('Trứng gà', 1, 'quả', 'cool')).id > x.id, true, 'mã mới không đụng mã cũ');
});

test('quá lâu thì không hoàn tác được nữa; lý do phải là đã dùng hoặc bỏ đi', async () => {
  const { put, out, call } = await home();
  const x = await put('Trứng gà', 5, 'quả', 'cool');
  expectError(await out(x, 'mất'), 400, 'invalid', 'reason');
  const { undoId } = ok(await out(x));
  await query("UPDATE stock_history SET happened_at = now() - INTERVAL '3 minutes' WHERE id = $1", [undoId]);
  expectError(await call('POST', `${F}/undo/${undoId}`), 404, 'undo_gone');
});

test('NFR-02: nhà B không xem, sửa, lấy ra hay hoàn tác được đồ của nhà A', async () => {
  const { catalog } = await fridge(lan);
  const mine = ok(await as(lan)('POST', '/household/foods', { name: 'Rau dền', categoryId: byName(catalog.categories, 'Rau củ').id, unitId: byName(catalog.units, 'bó').id }), 201).food;
  const line = { foodId: mine.id, quantity: 1, unitId: mine.unitId, location: 'cool' };
  const x = ok(await store(lan, [line]), 201).items.at(-1);
  const b = as(homeB), other = await fridge(homeB);
  assert.deepEqual([other.items.length, other.usual.length, byName(other.catalog.foods, 'Rau dền')], [0, 0, undefined]);
  expectError(await b('PUT', `${F}/${x.id}`, x), 404, 'item_gone');
  expectError(await b('POST', `${F}/${x.id}/out`, { reason: 'used', version: x.version }), 404, 'item_gone');
  expectError(await store(homeB, [line]), 409, 'food_gone');
  const { undoId } = ok(await as(minh)('POST', `${F}/${x.id}/out`, { reason: 'used', version: x.version }));
  expectError(await b('POST', `${F}/undo/${undoId}`), 404, 'undo_gone');
  ok(await as(lan)('POST', `${F}/undo/${undoId}`)); // người khác trong nhà hoàn tác được
  const alone = await s.newUser('Chưa có nhà');
  expectError(await as(alone)('GET', '/household/data'), 403, 'no_household');
  assert.equal((await s.call('GET', '/household/data')).status, 401);
});

test('món bị ẩn khỏi danh mục: đồ đang có vẫn đọc và sửa được, không cất thêm được', async () => {
  const { user, line, put, save } = await home();
  const x = await put('Khoai tây', 500, 'g', 'pantry');
  await query('UPDATE foods SET hidden_at = now() WHERE id = $1', [x.foodId]);
  const f = await fridge(user);
  assert.equal(f.catalog.foods.find((y) => y.id === x.foodId).hidden, true);
  ok(await save(x, { quantity: 200 }));
  expectError(await store(user, [line('Khoai tây', 1, 'kg', 'pantry')]), 409, 'food_gone');
  assert.equal((await fridge(homeB)).catalog.foods.some((y) => y.id === x.foodId), false);
  await query('UPDATE foods SET hidden_at = NULL WHERE id = $1', [x.foodId]);
});

test('BR-04: chủ hộ đổi ngưỡng nhắc từ 1 đến 14, thành viên thì không', async () => {
  const set = (who, warnDays) => as(who)('PUT', '/household/warn-days', { warnDays });
  assert.equal(ok(await set(lan, 14)).household.warnDays, 14);
  assert.equal(ok(await as(minh)('GET', '/me')).household.warnDays, 14);
  for (const n of [0, 15, 2.5, '3', null]) expectError(await set(lan, n), 400, 'invalid', 'warnDays');
  expectError(await set(minh, 5), 403, 'not_owner');
  assert.equal(ok(await set(lan, 1)).household.warnDays, 1);
});

test('NFR-06: tủ 1.000 dòng tải về dưới 1 giây', async (t) => {
  const { user, put } = await home();
  const x = await put('Cà chua', 1, 'g', 'cool');
  await query(`INSERT INTO fridge_items (household_id, food_id, quantity, unit_id, location, stored_on)
    SELECT i.household_id, (SELECT id FROM foods WHERE household_id IS NULL ORDER BY id OFFSET n % 32 LIMIT 1), 1, i.unit_id, 'cool', i.stored_on FROM fridge_items i, generate_series(1, 999) n WHERE i.id = $1`, [x.id]);
  const start = performance.now();
  const f = await fridge(user);
  const ms = performance.now() - start;
  t.diagnostic(`1.000 dòng: ${Math.round(ms)} ms`);
  assert.equal(f.items.length, 1000);
  assert.ok(ms < 1000, `${ms} ms`);
});
