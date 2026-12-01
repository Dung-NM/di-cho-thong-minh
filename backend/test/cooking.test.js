import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { query } from '../src/db/index.js';
import { takeFrom } from '../src/rules/cooking.js';
import { addDays, today } from '../src/rules/expiry.js';
import { startServer } from './support.js';

let s;
before(async () => {
  s = await startServer();
});
after(() => s.stop());

const g = { id: 1, kind: 'mass', factor: 1 }, kg = { id: 2, kind: 'mass', factor: 1000 }, cu = { id: 6, kind: 'count', factor: null };
const onion = [{ unitId: 6, kind: 'mass', factor: 150 }];

test('BR-05: lấy lần cất hết hạn trước, bỏ qua đồ quá hạn và đồ khác đơn vị', () => {
  const lots = [
    { id: 1, quantity: 300, unit: g, expiresOn: '2027-01-05' },
    { id: 2, quantity: 0.2, unit: kg, expiresOn: '2026-12-28' },
    { id: 3, quantity: 900, unit: g, expiresOn: '2026-12-26' },
    { id: 4, quantity: 2, unit: cu, expiresOn: null },
    { id: 5, quantity: 100, unit: g, expiresOn: null },
  ];
  const at = (n) => takeFrom(lots, n, g, [], '2026-12-27');
  assert.deepEqual(at(150), { takes: [{ id: 2, quantity: 0.15, all: false }], short: 0 });
  assert.deepEqual(at(450), { takes: [{ id: 2, quantity: 0.2, all: true }, { id: 1, quantity: 250, all: false }], short: 0 });
  assert.deepEqual(at(600).takes.map((t) => [t.id, t.all]), [[2, true], [1, true], [5, true]]);
  assert.equal(at(700).short, 100);
  assert.deepEqual(takeFrom([{ id: 4, quantity: 2, unit: cu, expiresOn: null }], 225, g, onion, '2026-12-27').takes, [{ id: 4, quantity: 1.5, all: false }]);
  assert.deepEqual(takeFrom([{ id: 4, quantity: 1, unit: cu, expiresOn: null }], 0.333, cu, [], '2026-12-27'), { takes: [{ id: 4, quantity: 0.333, all: false }], short: 0 });
});

const ok = (r, status = 200) => {
  assert.equal(r.status, status, JSON.stringify(r.error));
  return r.data;
};
const refused = (r, status, code) => assert.deepEqual([r.status, r.error?.code], [status, code], JSON.stringify(r));
let keys = 0;
const newKey = () => `lan-nau-${++keys}`;

/** Nhà có 700 g thịt bò (hết hạn mai) và 300 g thịt bò (còn lâu), 3 củ hành tây; món bò xào cho 4 người đã xếp tối nay. */
async function home() {
  const user = await s.newHousehold('Nhà thử');
  const call = (method, path, body, who = user) => s.call(method, path, { token: who.token, body });
  const all = async () => ok(await call('GET', '/household/data'));
  const { catalog } = await all();
  const idOf = (rows, name) => rows.find((x) => x.name === name)?.id ?? assert.fail(`thiếu ${name}`);
  const line = (name, quantity, unit) => ({ foodId: idOf(catalog.foods, name), quantity, unitId: idOf(catalog.units, unit) });
  const put = async (item, left) => {
    const { items } = ok(await call('POST', '/household/fridge', { requestId: newKey(), items: [{ ...item, location: 'cool' }] }), 201);
    const i = items.reduce((a, b) => (a.id > b.id ? a : b));
    ok(await call('PUT', `/household/fridge/${i.id}`, { version: i.version, quantity: i.quantity, unitId: i.unitId, location: 'cool', expiresOn: left === null ? null : addDays(today(), left), estimated: false }));
    return i.id;
  };
  const soon = await put(line('Thịt bò thăn', 700, 'g'), 1), later = await put(line('Thịt bò thăn', 0.3, 'kg'), 9), onions = await put(line('Hành tây', 3, 'củ'), null);
  const d = ok(await call('POST', '/household/recipes', { requestId: newKey(), name: 'Bò xào', servings: 4, steps: '', ingredients: [line('Thịt bò thăn', 800, 'g'), line('Hành tây', 2, 'củ')] }), 201);
  const recipe = d.recipes.find((r) => r.id === d.recipeId);
  const meal = ok(await call('POST', '/household/meals', { requestId: newKey(), date: today(), meal: 'dinner', recipeId: recipe.id, servings: 4 }), 201).meals[0];
  const cook = (more = {}, who) => call('POST', '/household/cook', { requestId: newKey(), mealId: meal.id, servings: 4, items: recipe.ingredients, ...more }, who);
  const stock = (view) => Object.fromEntries(view.items.map((i) => [i.id, i.quantity]));
  return { user, call, all, line, put, soon, later, onions, recipe, meal, cook, stock };
}

test('FR-14: nấu xong trừ tủ theo hạn gần trước, bữa thành đã nấu và không tính vào đồ cần mua; hoàn tác thì về như cũ', async () => {
  const h = await home();
  const before = await h.all();
  const body = { requestId: newKey() };
  const d = ok(await h.cook(body), 201);
  assert.deepEqual(h.stock(d), { [h.later]: 0.2, [h.onions]: 1 });
  assert.deepEqual(d.meals.map((m) => m.cooked), [true]);
  const again = ok(await h.cook(body), 201); // gửi lại
  assert.deepEqual([again.cookedId, h.stock(again)], [d.cookedId, h.stock(d)]);
  refused(await h.cook(), 409, 'meal_cooked');
  refused(await h.call('PUT', `/household/meals/${h.meal.id}`, { version: 2, date: today(), servings: 4 }), 409, 'meal_cooked');
  assert.equal(ok(await h.call('POST', '/household/plan/needs', { startsOn: today(), endsOn: today() })).needs.meals, 0);
  const history = await query('SELECT quantity, reason FROM stock_history WHERE cooked_id = $1 ORDER BY id', [d.cookedId]);
  assert.deepEqual(history, [{ quantity: 700, reason: 'used' }, { quantity: 0.1, reason: 'used' }, { quantity: 2, reason: 'used' }]);
  const [h1] = await query('SELECT id FROM stock_history WHERE cooked_id = $1 ORDER BY id', [d.cookedId]);
  refused(await h.call('POST', `/household/fridge/undo/${h1.id}`), 404, 'undo_gone'); // chỉ hoàn tác được cả lần nấu

  const undone = ok(await h.call('POST', `/household/cook/${d.cookedId}/undo`));
  assert.deepEqual(h.stock(undone), h.stock(before));
  assert.deepEqual(undone.items.map(({ id, expiresOn }) => [id, expiresOn]), before.items.map(({ id, expiresOn }) => [id, expiresOn]));
  assert.deepEqual(undone.meals.map((m) => m.cooked), [false]);
  assert.equal((await query('SELECT 1 FROM stock_history WHERE household_id = (SELECT household_id FROM meal_plans WHERE id = $1)', [h.meal.id])).length, 0);
  refused(await h.call('POST', `/household/cook/${d.cookedId}/undo`), 404, 'undo_gone');
});

test('hai người cùng bấm nấu một bữa: tủ chỉ trừ một lần', async () => {
  const h = await home();
  const minh = await s.joinHousehold(h.user);
  const both = await Promise.all([h.cook(), h.cook({}, minh)]);
  assert.deepEqual(both.map((r) => r.status).sort(), [201, 409]);
  assert.deepEqual(h.stock(await h.all()), { [h.later]: 0.2, [h.onions]: 1 });
});

test('tủ vừa vơi thì không trừ gì cả; dữ liệu sai thì báo; nhà khác không nấu được bữa này', async () => {
  const h = await home();
  const before = h.stock(await h.all());
  refused(await h.cook({ items: [h.line('Hành tây', 1, 'củ'), h.line('Thịt bò thăn', 1200, 'g')] }), 409, 'stock_changed');
  refused(await h.cook({ items: [h.line('Hành tây', 0, 'củ')] }), 400, 'invalid');
  refused(await h.cook({ servings: 0 }), 400, 'invalid');
  refused(await h.cook({ leftover: { servings: 5, location: 'cool' } }), 400, 'invalid');
  refused(await h.cook({ leftover: { servings: 1, location: 'pantry' } }), 400, 'invalid');
  const other = await s.newHousehold('Nhà khác');
  refused(await h.cook({}, other), 404, 'meal_gone');
  refused(await h.cook({ mealId: null, recipeId: h.recipe.id }, other), 404, 'recipe_gone');
  const after = await h.all();
  assert.deepEqual([h.stock(after), after.meals[0].cooked], [before, false]);
});

test('nấu thẳng từ công thức, không trừ món nào cũng được; xóa công thức thì lần nấu vẫn còn tên', async () => {
  const h = await home();
  const d = ok(await h.cook({ mealId: null, recipeId: h.recipe.id, items: [], servings: 2 }), 201);
  assert.deepEqual([d.items.length, d.meals[0].cooked], [3, false]);
  const [row] = await query('SELECT name, servings, cooked_on AS day FROM cooked WHERE id = $1', [d.cookedId]);
  assert.deepEqual(row, { name: 'Bò xào', servings: 2, day: today() });
});

test('FR-25, BR-12: nấu 6 phần cất lại 2 phần: vào mục món đã nấu, có hạn, được nhắc, nguyên liệu và đồ cần mua không đổi vì nó', async () => {
  const h = await home();
  const d = ok(await h.cook({ servings: 6, leftover: { servings: 2, location: 'cool' } }), 201);
  assert.deepEqual(h.stock(d), { [h.later]: 0.2, [h.onions]: 1 });
  const [left] = d.leftovers;
  assert.deepEqual(left, { id: left.id, name: 'Bò xào', servings: 2, location: 'cool', storedOn: today(), expiresOn: addDays(today(), 3), estimated: true, version: 1 });
  const { reminder } = ok(await h.call('POST', '/household/reminder'));
  assert.equal(reminder.body, 'Bò xào còn 3 ngày.');

  const path = `/household/leftovers/${left.id}`;
  const frozen = ok(await h.call('PUT', path, { version: 1, servings: 2, location: 'freezer', expiresOn: addDays(today(), 30), estimated: false })).leftovers[0];
  assert.deepEqual([frozen.location, frozen.expiresOn, frozen.estimated, frozen.version], ['freezer', addDays(today(), 30), false, 2]);
  refused(await h.call('PUT', path, { version: 1, servings: 2, location: 'cool' }), 409, 'changed');
  refused(await h.call('POST', `${path}/out`, { version: 2, reason: 'used', servings: 3 }), 400, 'invalid');
  const one = ok(await h.call('POST', `${path}/out`, { version: 2, reason: 'used', servings: 1 }));
  assert.equal(one.leftovers[0].servings, 1);
  const none = ok(await h.call('POST', `${path}/out`, { version: 3, reason: 'discarded', servings: 1 }));
  assert.deepEqual(none.leftovers, []);
  refused(await h.call('POST', `${path}/out`, { version: 4, reason: 'used', servings: 1 }), 404, 'item_gone');
  ok(await h.call('POST', `/household/leftovers/undo/${none.undoId}`));
  const back = ok(await h.call('POST', `/household/leftovers/undo/${one.undoId}`)).leftovers;
  assert.deepEqual([back[0].id, back[0].servings, back[0].expiresOn], [left.id, 2, addDays(today(), 30)]);
  refused(await h.call('POST', `/household/leftovers/undo/${one.undoId}`), 404, 'undo_gone');
});

test('hoàn tác lần nấu thì phần thừa vừa cất cũng bỏ', async () => {
  const h = await home();
  const d = ok(await h.cook({ leftover: { servings: 1, location: 'freezer' } }), 201);
  assert.equal(d.leftovers.length, 1);
  assert.deepEqual(ok(await h.call('POST', `/household/cook/${d.cookedId}/undo`)).leftovers, []);
});

test('lấy ra một phần: lịch sử ghi đúng phần đó, hoàn tác cộng lại; lấy nhiều hơn số đang có thì không được', async () => {
  const h = await home();
  const out = async (id, more) => {
    const { version } = (await h.all()).items.find((i) => i.id === id);
    return h.call('POST', `/household/fridge/${id}/out`, { reason: 'used', version, ...more });
  };
  refused(await out(h.soon, { quantity: 701 }), 400, 'invalid');
  const part = ok(await out(h.soon, { quantity: 250 }));
  assert.equal(h.stock(part)[h.soon], 450);
  const rest = ok(await out(h.soon, { reason: 'discarded' }));
  assert.equal(h.stock(rest)[h.soon], undefined);
  assert.deepEqual(await query('SELECT quantity, reason, expired FROM stock_history WHERE id IN ($1, $2) ORDER BY id', [part.undoId, rest.undoId]), [
    { quantity: 250, reason: 'used', expired: false },
    { quantity: 450, reason: 'discarded', expired: false },
  ]);
  assert.equal(h.stock(ok(await h.call('POST', `/household/fridge/undo/${part.undoId}`)))[h.soon], 250); // dòng đã mất thì dựng lại với đúng phần trả về
  assert.equal(h.stock(ok(await h.call('POST', `/household/fridge/undo/${rest.undoId}`)))[h.soon], 700);
});

test('đồ bỏ đi khi đã quá hạn được ghi là hết hạn', async () => {
  const h = await home();
  const id = await h.put(h.line('Cà chua', 200, 'g'), -1);
  const { version } = (await h.all()).items.find((i) => i.id === id);
  const { undoId } = ok(await h.call('POST', `/household/fridge/${id}/out`, { reason: 'discarded', version }));
  assert.deepEqual(await query('SELECT expired FROM stock_history WHERE id = $1', [undoId]), [{ expired: true }]);
});
