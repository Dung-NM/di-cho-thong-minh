import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { one, query } from '../src/db/index.js';
import { addDays, today } from '../src/rules/expiry.js';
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
const expectError = (r, status, code, field) => {
  assert.equal(r.status, status, JSON.stringify(r));
  assert.equal(r.error.code, code);
  if (field !== undefined) assert.equal(r.error.field, field);
};
let keys = 0;
const newKey = () => `lan-gui-${++keys}`;
const L = '/household/lists';

/** Một nhà mới cho từng bài. `who` để gọi thay cho người khác trong nhà. */
async function home() {
  const user = await s.newHousehold('Nhà thử');
  const call = (method, path, body, who = user) => s.call(method, path, { token: who.token, body });
  const all = async () => ok(await call('GET', '/household/data'));
  const { catalog } = await all();
  const idOf = (rows, name) => rows.find((x) => x.name === name)?.id ?? assert.fail(`thiếu ${name}`);
  const line = (name, quantity, unit) => ({ foodId: idOf(catalog.foods, name), quantity, unitId: idOf(catalog.units, unit) });
  const add = (id, items, requestId = newKey(), who) => call('POST', `${L}/${id}/items`, { requestId, items }, who);
  const create = (body = {}) => call('POST', L, { requestId: newKey(), name: 'Đi chợ', startsOn: today(), endsOn: today(), ...body });
  const status = (id, to, who) => call('PUT', `${L}/${id}/status`, { status: to }, who);
  const listOf = (d, id) => d.lists.find((l) => l.id === id);
  /** Danh sách đang mua có sẵn các món này. */
  const shopping = async (...items) => {
    const { listId } = ok(await create(), 201);
    ok(await add(listId, items));
    return listOf(ok(await status(listId, 'shopping')), listId);
  };
  const mark = (item, action, key, more = {}) => ({ requestId: newKey(), action, key, itemId: item.id, day: today(), quantity: item.quantity, location: 'cool', expiresOn: addDays(today(), 3), estimated: true, price: null, ...more });
  const send = (marks, who) => call('POST', '/household/marks', { marks }, who);
  /** Gửi một việc và chắc là nó được nhận. */
  const done = async (m, who) => {
    const d = ok(await send([m], who));
    assert.equal(d.results[0].error, null, JSON.stringify(d.results));
    return d;
  };
  const refused = async (m, code, who) => {
    const d = ok(await send([m], who));
    assert.equal(d.results[0].error?.code, code);
    return d;
  };
  const store = async (name, quantity, unit) => ok(await call('POST', '/household/fridge', { requestId: newKey(), items: [{ ...line(name, quantity, unit), location: 'cool' }] }), 201).items.at(-1);
  const total = (d, name) => d.items.filter((i) => i.foodId === line(name, 1, 'g').foodId).reduce((n, i) => n + i.quantity * (i.unitId === idOf(catalog.units, 'kg') ? 1000 : 1), 0);
  return { user, catalog, call, all, idOf, line, add, create, status, listOf, shopping, mark, send, done, refused, store, total };
}

// ---------- FR-03: danh sách ----------

test('FR-03: tạo danh sách theo ngày và theo tuần, gửi lại không thành hai', async () => {
  const { create, all, call } = await home();
  const requestId = newKey();
  const { listId, lists } = ok(await create({ requestId, name: '  Đi chợ   27/12 ' }), 201);
  assert.deepEqual(lists, [{ id: listId, name: 'Đi chợ 27/12', startsOn: today(), endsOn: today(), status: 'draft', fromPlan: false, items: [] }]);
  assert.equal(ok(await create({ requestId }), 201).listId, listId);
  const week = ok(await create({ endsOn: addDays(today(), 6) }), 201);
  assert.equal(week.lists.length, 2);
  for (const [change, field] of [[{ name: ' ' }, 'name'], [{ name: 'x'.repeat(81) }, 'name'], [{ startsOn: '2026-02-30' }, 'startsOn'], [{ endsOn: addDays(today(), -1) }, 'endsOn'], [{ endsOn: addDays(today(), 14) }, 'endsOn'], [{ requestId: '' }, 'requestId']]) {
    expectError(await create(change), 400, 'invalid', field);
  }
  assert.equal(ok(await call('PUT', `${L}/${listId}`, { name: 'Đồ nướng' })).lists[0].name, 'Đồ nướng');
  assert.equal((await all()).lists.length, 2);
});

test('FR-03, BR-01: dòng số lượng 0 thì báo lỗi, không lưu; một món sai thì không thêm món nào', async () => {
  const { create, add, line, all, listOf } = await home();
  const { listId } = ok(await create(), 201);
  const good = line('Trứng gà', 10, 'quả'), key = newKey();
  for (const bad of [{ ...good, quantity: 0 }, { ...good, quantity: -1 }, { ...good, quantity: '3' }, { ...good, unitId: 9999 }]) expectError(await add(listId, [good, bad], key), 400, 'invalid');
  expectError(await add(listId, [good, { ...good, foodId: 9999 }], key), 409, 'food_gone');
  expectError(await add(listId, [], key), 400, 'invalid', 'items');
  assert.deepEqual(listOf(await all(), listId).items, []);
  assert.equal(listOf(ok(await add(listId, [good], key)), listId).items.length, 1);
  assert.equal(listOf(ok(await add(listId, [good], key)), listId).items[0].quantity, 10, 'gửi lại không cộng đôi');
});

test('BR-02: thêm món đã ghi thì cộng vào dòng cũ, không quy đổi được thì thành dòng riêng', async () => {
  const { create, add, line, listOf, idOf, catalog } = await home();
  const { listId } = ok(await create(), 201);
  const items = async (...lines) => listOf(ok(await add(listId, lines)), listId).items.map((i) => [i.quantity, i.unitId]);
  const [g, kg, qua] = ['g', 'kg', 'quả'].map((u) => idOf(catalog.units, u));
  assert.deepEqual(await items(line('Thịt bò thăn', 500, 'g')), [[500, g]]);
  assert.deepEqual(await items(line('Thịt bò thăn', 1, 'kg')), [[1500, g]]);
  assert.deepEqual(await items(line('Thịt bò thăn', 2, 'quả')), [[1500, g], [2, qua]]);
  assert.deepEqual(await items(line('Thịt bò thăn', 1, 'quả'), line('Thịt bò thăn', 0.5, 'g')), [[1500.5, g], [3, qua]]);
  assert.deepEqual((await items(line('Gạo ST25', 5, 'kg'))).at(-1), [5, kg]);
  assert.deepEqual((await items(line('Gạo ST25', 200, 'g'))).at(-1), [5.2, kg]);
});

test('BR-02: 1 củ hành tây bằng 150 g nên cộng được với g', async () => {
  const { create, add, line, listOf, catalog } = await home();
  const onion = catalog.foods.find((f) => f.name === 'Hành tây');
  await query("INSERT INTO food_conversions (food_id, unit_id, kind, factor) VALUES ($1, $2, 'mass', 150) ON CONFLICT DO NOTHING", [onion.id, line('Hành tây', 1, 'củ').unitId]);
  const { listId } = ok(await create(), 201);
  ok(await add(listId, [line('Hành tây', 300, 'g')]));
  const [item, ...rest] = listOf(ok(await add(listId, [line('Hành tây', 2, 'củ')])), listId).items;
  assert.deepEqual([item.quantity, rest.length], [600, 0]);
});

test('sửa và bỏ một dòng; hai người cùng sửa thì người sau được báo', async () => {
  const { user, create, add, line, listOf, call } = await home();
  const minh = await s.joinHousehold(user, 'Minh');
  const { listId } = ok(await create(), 201);
  const [egg] = listOf(ok(await add(listId, [line('Trứng gà', 10, 'quả')])), listId).items;
  const save = (quantity, who, version = 1) => call('PUT', `${L}/${listId}/items/${egg.id}`, { quantity, unitId: egg.unitId, version }, who);
  expectError(await save(0), 400, 'invalid', 'quantity');
  assert.equal(listOf(ok(await save(12)), listId).items[0].quantity, 12);
  ok(await save(12)); // gửi lại
  expectError(await save(20, minh), 409, 'changed');
  assert.equal(listOf(ok(await save(20, minh, 2)), listId).items[0].quantity, 20);
  const del = () => call('DELETE', `${L}/${listId}/items/${egg.id}`);
  assert.equal(listOf(ok(await del()), listId).items.length, 0);
  ok(await del());
  expectError(await save(5), 404, 'line_gone');
});

test('BR-07: đúng thứ tự trạng thái; hoàn thành hoặc đã hủy thì không sửa được', async () => {
  const { create, add, line, status, call, listOf, all } = await home();
  const make = async () => ok(await create(), 201).listId;
  const a = await make();
  expectError(await status(a, 'shopping'), 400, 'empty');
  ok(await add(a, [line('Trứng gà', 10, 'quả')]));
  expectError(await status(a, 'done'), 409, 'wrong_status');
  expectError(await status(a, 'draft'), 400, 'invalid', 'status');
  assert.equal(listOf(ok(await status(a, 'shopping')), a).status, 'shopping');
  ok(await status(a, 'shopping'));
  ok(await add(a, [line('Cà chua', 500, 'g')])); // đang mua vẫn thêm món được
  expectError(await call('DELETE', `${L}/${a}`), 409, 'wrong_status');
  assert.equal(listOf(ok(await status(a, 'done')), a).status, 'done');
  ok(await status(a, 'done'));
  const b = await make();
  assert.equal(listOf(ok(await status(b, 'cancelled')), b).status, 'cancelled');
  for (const id of [a, b]) {
    const item = listOf(await all(), id).items[0]?.id ?? 1;
    for (const r of [await status(id, 'shopping'), await add(id, [line('Cà chua', 1, 'g')]), await call('PUT', `${L}/${id}`, { name: 'x' }), await call('PUT', `${L}/${id}/items/${item}`, { quantity: 1, unitId: 1, version: 1 }), await call('DELETE', `${L}/${id}/items/${item}`), await call('DELETE', `${L}/${id}`)]) expectError(r, 409, 'list_closed');
  }
  expectError(await status(b, 'done'), 409, 'list_closed');
  assert.deepEqual((await all()).lists.map((l) => l.id), [b, a], 'đóng sau đứng trước');
});

test('xóa danh sách nháp rồi hoàn tác thì các món còn nguyên; quá lâu thì thôi', async () => {
  const { create, add, line, call, listOf } = await home();
  const { listId } = ok(await create(), 201);
  const before = listOf(ok(await add(listId, [line('Trứng gà', 10, 'quả')])), listId);
  const del = () => call('DELETE', `${L}/${listId}`);
  assert.equal(ok(await del()).lists.length, 0);
  ok(await del());
  expectError(await add(listId, [line('Trứng gà', 1, 'quả')]), 404, 'list_gone');
  const undo = () => call('POST', `${L}/${listId}/restore`);
  assert.deepEqual(ok(await undo()).lists, [before]);
  ok(await undo());
  ok(await del());
  await query("UPDATE shopping_lists SET deleted_at = now() - INTERVAL '3 minutes' WHERE id = $1", [listId]);
  expectError(await undo(), 404, 'undo_gone');
});

// ---------- FR-05, BR-13: đánh dấu ----------

test('FR-05: tủ có 200 g thịt, đánh dấu đã mua 1 kg thì tủ có 1.200 g; bỏ đánh dấu thì về như trước', async () => {
  const { shopping, line, store, mark, done, total, listOf, all } = await home();
  await store('Thịt bò thăn', 200, 'g');
  const before = await all();
  const list = await shopping(line('Thịt bò thăn', 1, 'kg'));
  const [item] = list.items;
  let d = await done(mark(item, 'buy', 'danh-dau-1', { price: 280000 }));
  assert.equal(total(d, 'Thịt bò thăn'), 1200);
  assert.deepEqual(listOf(d, list.id).items[0].bought, { key: 'danh-dau-1', by: before.me.id, quantity: 1, price: 280000, location: 'cool', expiresOn: addDays(today(), 3), estimated: true });
  assert.equal(d.items.at(-1).storedOn, today());
  d = await done(mark(item, 'unbuy', 'danh-dau-1'));
  assert.deepEqual(d.items, before.items);
  assert.deepEqual(d.usual, before.usual.map((u) => ({ ...u, quantity: 1, unitId: item.unitId })), 'số lần mua trở về như cũ');
  assert.equal(listOf(d, list.id).items[0].bought, null);
});

test('BR-13: mua 1 kg, dùng 300 g rồi bỏ đánh dấu thì trừ 700 g còn lại, không đụng đồ khác', async () => {
  const { shopping, line, store, mark, done, total, call } = await home();
  await store('Thịt bò thăn', 200, 'g');
  const [item] = (await shopping(line('Thịt bò thăn', 1000, 'g'))).items;
  const lot = (await done(mark(item, 'buy', 'danh-dau-1'))).items.at(-1);
  ok(await call('PUT', `/household/fridge/${lot.id}`, { ...lot, quantity: 700 }));
  assert.equal(total(await done(mark(item, 'unbuy', 'danh-dau-1')), 'Thịt bò thăn'), 200);
});

test('BR-13: đổi đơn vị trong tủ, gộp thêm đồ khác, hay đã lấy hết rồi mới bỏ đánh dấu', async () => {
  const { shopping, line, mark, done, call, idOf, catalog, all } = await home();
  const list = await shopping(line('Thịt bò thăn', 1000, 'g'), line('Cà chua', 500, 'g'), line('Trứng gà', 10, 'quả'), line('Hành lá', 100, 'g'));
  const lots = [];
  for (const [i, item] of list.items.entries()) lots.push((await done(mark(item, 'buy', `danh-dau-${i}`))).items.at(-1));
  const change = (lot, more) => call('PUT', `/household/fridge/${lot.id}`, { ...lot, ...more });
  ok(await change(lots[0], { quantity: 0.4, unitId: idOf(catalog.units, 'kg') })); // còn 0,4 kg của 1.000 g
  ok(await change(lots[1], { quantity: 700 })); // đổ thêm 200 g có sẵn vào
  ok(await change(lots[2], { quantity: 2, unitId: idOf(catalog.units, 'hộp') })); // ghi lại theo đơn vị không quy đổi được
  const { undoId } = ok(await call('POST', `/household/fridge/${lots[3].id}/out`, { reason: 'used', version: 1 }));
  for (const [i, item] of list.items.entries()) await done(mark(item, 'unbuy', `danh-dau-${i}`));
  const d = await all();
  assert.deepEqual(d.items.map((i) => [i.foodId, i.quantity]), [[lots[1].foodId, 200]]);
  assert.ok(d.lists[0].items.every((i) => i.bought === null));
  assert.equal((await one('SELECT count(*) AS n FROM stock_history WHERE id = $1', [undoId])).n, 1, 'lịch sử giữ nguyên');
  expectError(await call('POST', `/household/fridge/undo/${undoId}`), 404, 'undo_gone');
  await done(mark(list.items[3], 'buy', 'danh-dau-lai'));
});

test('sửa lần mua: tủ chỉ thêm bớt phần chênh, giá để trống được', async () => {
  const { shopping, line, mark, done, refused, call, listOf } = await home();
  const list = await shopping(line('Thịt bò thăn', 1000, 'g'));
  const [item] = list.items;
  const lot = (await done(mark(item, 'buy', 'danh-dau-1', { price: 5000 }))).items[0];
  ok(await call('PUT', `/household/fridge/${lot.id}`, { ...lot, quantity: 700 })); // đã dùng 300 g
  let d = await done(mark(item, 'edit', 'danh-dau-1', { quantity: 1200, location: 'freezer', expiresOn: '2027-05-01', estimated: false }));
  assert.deepEqual([d.items[0].quantity, d.items[0].location, d.items[0].expiresOn, d.items[0].estimated], [900, 'freezer', '2027-05-01', false]);
  d = await done(mark(item, 'edit', 'danh-dau-1', { quantity: 1100, location: null, expiresOn: null })); // máy kia tưởng tủ đã hết món này
  assert.deepEqual([d.items[0].quantity, d.items[0].location, d.items[0].expiresOn, d.items[0].estimated], [800, 'freezer', '2027-05-01', false]);
  d = await done(mark(item, 'edit', 'danh-dau-1', { quantity: 1200, location: 'freezer', expiresOn: '2027-05-01', estimated: false }));
  assert.deepEqual([listOf(d, list.id).items[0].bought.quantity, listOf(d, list.id).items[0].bought.price], [1200, null]);
  d = await done(mark(item, 'edit', 'danh-dau-1', { quantity: 200 })); // ít hơn cả phần đã dùng
  assert.equal(d.items.length, 0);
  assert.equal(listOf(d, list.id).items[0].bought.location, null);
  d = await done(mark(item, 'edit', 'danh-dau-1', { quantity: 200, price: 9000 }));
  assert.deepEqual([d.items.length, listOf(d, list.id).items[0].bought.price], [0, 9000]);
  await done(mark(item, 'unbuy', 'danh-dau-1'));
  await refused(mark(item, 'edit', 'danh-dau-1'), 'not_bought');
});

test('hai người cùng đánh dấu một món: tủ cộng một lần, người sau được báo ai đã mua', async () => {
  const { user, shopping, line, mark, send, done, refused, all } = await home();
  const minh = await s.joinHousehold(user, 'Minh');
  const [item] = (await shopping(line('Thịt bò thăn', 500, 'g'))).items;
  const two = await Promise.all([send([mark(item, 'buy', 'cua-lan-1')]), send([mark(item, 'buy', 'cua-minh-1')], minh)]);
  assert.deepEqual(two.map((r) => r.data.results[0].error?.code ?? null).sort(), ['already_bought', null]);
  assert.equal((await all()).items.length, 1);
  const won = two[0].data.results[0].error ? 'cua-minh-1' : 'cua-lan-1';
  const lost = won === 'cua-lan-1' ? 'cua-minh-1' : 'cua-lan-1';
  const r = ok(await send([mark(item, 'edit', lost), mark(item, 'unbuy', lost)]));
  assert.match(r.results[0].error.message, won === 'cua-minh-1' ? /^Minh đã đánh dấu trước/ : /^Lan đã đánh dấu trước/);
  assert.equal(r.results[1].error, null);
  assert.equal(r.items.length, 1, 'bỏ đánh dấu muộn không đụng lần đánh dấu của người kia');
  assert.equal((await done(mark(item, 'unbuy', won), minh)).items.length, 0, 'người khác trong nhà bỏ đánh dấu được');
  await refused(mark({ id: 999999, quantity: 1 }, 'buy', 'danh-dau-x'), 'line_gone');
});

test('NFR-05: gửi lại bao nhiêu lần, gửi song song hay gói tin cũ tới muộn thì tủ vẫn đúng', async () => {
  const { shopping, line, mark, send, total, all } = await home();
  const [item] = (await shopping(line('Thịt bò thăn', 500, 'g'))).items;
  const buy = mark(item, 'buy', 'danh-dau-1'), unbuy = mark(item, 'unbuy', 'danh-dau-1'), again = mark(item, 'buy', 'danh-dau-2', { quantity: 700 });
  await Promise.all([send([buy]), send([buy]), send([buy])]);
  assert.equal(total(await all(), 'Thịt bò thăn'), 500);
  ok(await send([buy, unbuy]));
  assert.equal(total(await all(), 'Thịt bò thăn'), 0);
  ok(await send([buy])); // gói cũ tới muộn không được đánh dấu lại
  assert.equal(total(await all(), 'Thịt bò thăn'), 0);
  ok(await send([buy, unbuy, again]));
  ok(await send([unbuy, again]));
  assert.equal(total(await all(), 'Thịt bò thăn'), 700);
  assert.equal((await one('SELECT times FROM household_usuals WHERE food_id = $1 AND household_id = (SELECT household_id FROM shopping_lists WHERE id = (SELECT list_id FROM shopping_items WHERE id = $2))', [item.foodId, item.id])).times, 1);
});

test('một việc bị từ chối không kéo theo việc khác; dữ liệu sai không làm hỏng cả loạt', async () => {
  const { shopping, line, mark, send, catalog } = await home();
  const list = await shopping(line('Thịt bò thăn', 500, 'g'), line('Trứng gà', 10, 'quả'));
  const [meat, egg] = list.items;
  const bad = [{ quantity: 0 }, { location: 'x' }, { price: -1 }, { price: 1.5 }, { expiresOn: 'mai' }, { action: 'ăn' }, { key: '' }].map((x) => mark(meat, 'buy', 'danh-dau-1', x));
  const d = ok(await send([...bad, null, mark(egg, 'buy', 'danh-dau-2')]));
  assert.deepEqual(d.results.map((r) => r.error?.code ?? null), [...bad.map(() => 'invalid'), 'invalid', null]);
  assert.equal(d.items.length, 1);
  expectError(await send([]), 400, 'invalid', 'marks');
  expectError(await send(Array(101).fill(bad[0])), 400, 'invalid', 'marks');
  assert.ok(catalog);
});

test('BR-13: chỉ đánh dấu và bỏ đánh dấu khi đang mua', async () => {
  const { create, add, line, mark, status, listOf, refused, done, all } = await home();
  const { listId } = ok(await create(), 201);
  const [item, other] = listOf(ok(await add(listId, [line('Trứng gà', 10, 'quả'), line('Cà chua', 500, 'g')])), listId).items;
  await refused(mark(item, 'buy', 'danh-dau-1'), 'wrong_status');
  ok(await status(listId, 'shopping'));
  await done(mark(item, 'buy', 'danh-dau-1'));
  ok(await status(listId, 'done'));
  await refused(mark(item, 'unbuy', 'danh-dau-1'), 'list_closed');
  await refused(mark(other, 'buy', 'danh-dau-2'), 'list_closed');
  assert.equal((await all()).items.length, 1, 'hoàn thành thì món đã mua vẫn ở trong tủ');
});

test('đánh dấu lúc mất mạng hôm qua, hôm nay mới gửi: ngày cất là hôm qua; đồng hồ sai thì lấy hôm nay', async () => {
  const { shopping, line, mark, done } = await home();
  const list = await shopping(line('Trứng gà', 10, 'quả'), line('Cà chua', 500, 'g'), line('Thịt bò thăn', 500, 'g'));
  await query("UPDATE shopping_lists SET created_at = now() - INTERVAL '2 days' WHERE id = $1", [list.id]);
  const days = [];
  for (const [i, day] of [addDays(today(), -1), addDays(today(), 5), '2020-01-01'].entries()) days.push((await done(mark(list.items[i], 'buy', `danh-dau-${i}`, { day }))).items.at(-1).storedOn);
  assert.deepEqual(days, [addDays(today(), -1), today(), today()]);
});

test('NFR-02: nhà B không xem, sửa hay đánh dấu được danh sách của nhà A', async () => {
  const a = await home(), b = await home();
  const list = await a.shopping(a.line('Trứng gà', 10, 'quả'));
  const [item] = list.items;
  assert.deepEqual((await b.all()).lists, []);
  const at = `${L}/${list.id}`;
  for (const r of [await b.add(list.id, [b.line('Cà chua', 1, 'g')]), await b.status(list.id, 'done'), await b.call('PUT', at, { name: 'x' }), await b.call('DELETE', at), await b.call('PUT', `${at}/items/${item.id}`, item), await b.call('DELETE', `${at}/items/${item.id}`)]) expectError(r, 404, 'list_gone');
  expectError(await b.call('POST', `${at}/restore`), 404, 'undo_gone');
  await b.refused(b.mark(item, 'buy', 'danh-dau-b'), 'list_gone');
  assert.deepEqual(a.listOf(await a.all(), list.id), list);
  assert.equal((await b.all()).items.length, 0);
});

test('món bị ẩn khỏi danh mục: dòng đang có vẫn đọc và mua được, không thêm mới được', async () => {
  const { shopping, line, add, mark, done, listOf } = await home();
  const list = await shopping(line('Khoai tây', 500, 'g'));
  const [item] = list.items;
  await query('UPDATE foods SET hidden_at = now() WHERE id = $1', [item.foodId]);
  expectError(await add(list.id, [line('Khoai tây', 1, 'kg')]), 409, 'food_gone');
  const d = await done(mark(item, 'buy', 'danh-dau-1'));
  assert.equal(d.catalog.foods.find((f) => f.id === item.foodId).hidden, true);
  assert.ok(listOf(d, list.id).items[0].bought);
  await query('UPDATE foods SET hidden_at = NULL WHERE id = $1', [item.foodId]);
});

test('dữ liệu gửi về được nén, và 60 danh sách cũ chỉ gửi 50 cái gần nhất', async (t) => {
  const { shopping, line, status, user, all } = await home();
  const list = await shopping(line('Trứng gà', 10, 'quả'));
  ok(await status(list.id, 'done'));
  await query(`INSERT INTO shopping_lists (household_id, name, starts_on, ends_on, status, closed_at) SELECT household_id, 'cũ ' || n, starts_on, ends_on, 'done', closed_at - n * INTERVAL '1 day' FROM shopping_lists, generate_series(1, 59) n WHERE id = $1`, [list.id]);
  const d = await all();
  assert.deepEqual([d.lists.length, d.lists[0].id, d.lists[49].name], [50, list.id, 'cũ 49']);
  const res = await fetch(`${s.base}/household/data`, { headers: { authorization: `Bearer ${user.token}`, 'accept-encoding': 'gzip' } });
  assert.equal(res.headers.get('content-encoding'), 'gzip');
  t.diagnostic(`${JSON.stringify(d).length} byte trước khi nén`);
});
