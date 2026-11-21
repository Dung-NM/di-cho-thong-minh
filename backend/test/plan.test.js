import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { query } from '../src/db/index.js';
import { addDays, today } from '../src/rules/expiry.js';
import { planNeeds } from '../src/rules/needs.js';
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
const newKey = () => `mua-gui-${++keys}`;
const day = (n) => addDays(today(), n);

// ---------- Phép tính ----------

const units = new Map([{ id: 1, kind: 'mass', factor: 1 }, { id: 2, kind: 'mass', factor: 1000 }, { id: 5, kind: 'count' }, { id: 6, kind: 'count' }, { id: 7, kind: 'count' }].map((u) => [u.id, u]));
const [G, KG, QUA, CU, BO] = [1, 2, 5, 6, 7];
const foods = new Map([
  [1, { unitId: G, conversions: [] }], // thịt
  [2, { unitId: CU, conversions: [{ unitId: CU, kind: 'mass', factor: 150 }] }], // hành tây, 1 củ = 150 g
  [3, { unitId: QUA, conversions: [] }], // trứng
  [4, { unitId: BO, conversions: [] }], // rau, không đổi được sang g
  [5, { unitId: KG, conversions: [] }], // gà
]);
const use = (foodId, quantity, unitId, d = '2026-03-06') => ({ foodId, quantity, unitId, day: d });
const lot = (foodId, quantity, unitId, expiresOn = null) => ({ foodId, quantity, unitId, expiresOn });
const calc = (lines, stock = []) => planNeeds({ lines, stock, foods, units });
/** Chỉ so những phần nêu ra. */
const check = (rows, ...want) => {
  assert.equal(rows.length, want.length, JSON.stringify(rows));
  want.forEach((w, i) => assert.deepEqual(Object.fromEntries(Object.keys(w).map((k) => [k, rows[i][k]])), w));
};

test('BR-03: cần trừ phần còn hạn; đủ rồi thì không mua', () => {
  check(calc([use(1, 750, G)], [lot(1, 749, G)]), { need: 750, have: 749, buy: 1, unitId: G });
  check(calc([use(1, 750, G)], [lot(1, 750, G)]), { buy: 0, full: 750, stock: 750 });
  check(calc([use(1, 750, G)], [lot(1, 0.9, KG)]), { buy: 0, stock: 900 });
  check(calc([use(1, 750, G)], [lot(1, 200, G, '2026-03-06')]), { need: 750, have: 200, buy: 550 }); // hết hạn đúng ngày nấu vẫn dùng được
  check(calc([use(1, 750, G)]), { have: 0, buy: 750, late: 0, check: false });
});

test('BR-05: hạn dùng so với ngày nấu của từng bữa', () => {
  check(calc([use(1, 750, G)], [lot(1, 750, G, '2026-03-03')]), { have: 0, buy: 750, late: 750 });
  // Thứ Ba dùng 500 g trong tủ, 250 g còn lại không để được tới thứ Sáu.
  check(calc([use(1, 750, G, '2026-03-06'), use(1, 500, G, '2026-03-03')], [lot(1, 750, G, '2026-03-03')]), { need: 1250, have: 500, buy: 750, late: 250 });
  // Đồ sắp hết hạn dùng cho bữa sớm, đồ để lâu dành cho bữa sau, dù cất theo thứ tự nào.
  check(calc([use(1, 500, G, '2026-03-03'), use(1, 500, G)], [lot(1, 500, G), lot(1, 500, G, '2026-03-04')]), { have: 1000, buy: 0, late: 0 });
});

test('BR-02: cộng gộp khi đổi được đơn vị, không đổi được thì hai dòng và nhắc kiểm tra', () => {
  check(calc([use(1, 1, KG), use(1, 200, G)]), { need: 1200, unitId: G, check: false });
  check(calc([use(2, 300, G), use(2, 1, CU)], [lot(2, 150, G)]), { need: 3, have: 1, buy: 2, unitId: CU });
  check(calc([use(4, 300, G), use(4, 2, BO)], [lot(4, 1, BO)]), { unitId: G, buy: 300, other: [], check: true }, { unitId: BO, need: 2, have: 1, buy: 1, check: true });
  check(calc([use(3, 3, QUA)], [lot(3, 200, G)]), { buy: 3, have: 0, other: [{ quantity: 200, unitId: G }], check: true });
  check(calc([use(3, 3, QUA)], [lot(3, 200, G, '2026-03-01')]), { buy: 3, other: [], check: false }); // đồ quá hạn thì khỏi nhắc
});

test('đồ đếm được làm tròn lên, chia khẩu phần không bị lệch vì số lẻ', () => {
  check(calc([use(3, 1.5, QUA)]), { need: 1.5, buy: 2 });
  check(calc([use(3, 1 / 3, QUA), use(3, 1 / 3, QUA), use(3, 1 / 3, QUA)]), { need: 1, buy: 1 });
  check(calc([use(3, 2 / 3, QUA), use(3, 2 / 3, QUA), use(3, 2 / 3, QUA)], [lot(3, 2, QUA)]), { need: 2, buy: 0 });
  check(calc([use(3, 2.5, QUA)], [lot(3, 0.75, QUA)]), { have: 0.75, buy: 2, full: 3 });
  check(calc([use(1, 1000 / 3, G)]), { need: 333, buy: 334 });
  check(calc([use(1, 0.04, G)]), { need: 0.1, buy: 1 });
  check(calc([use(5, 0.55, KG)], [lot(5, 499.6, G)]), { need: 0.55, have: 0.499, buy: 0.051, unitId: KG });
});

// ---------- Máy chủ ----------

async function home() {
  const user = await s.newHousehold('Nhà thử');
  const call = (method, path, body, who = user) => s.call(method, path, { token: who.token, body });
  const all = async () => ok(await call('GET', '/household/data'));
  const { catalog } = await all();
  const idOf = (rows, name) => rows.find((x) => x.name === name)?.id ?? assert.fail(`thiếu ${name}`);
  const line = (name, quantity, unit) => ({ foodId: idOf(catalog.foods, name), quantity, unitId: idOf(catalog.units, unit) });
  let n = 0;
  const cook = async (d, servings, ...ingredients) => {
    const { recipeId } = ok(await call('POST', '/household/recipes', { requestId: newKey(), name: `Món ${++n}`, servings: 4, steps: '', ingredients }), 201);
    ok(await call('POST', '/household/meals', { requestId: newKey(), date: day(d), meal: 'dinner', recipeId, servings }), 201);
    return recipeId;
  };
  const put = async (l, expiresOn) => {
    const { items } = ok(await call('POST', '/household/fridge', { requestId: newKey(), items: [{ ...l, location: 'cool' }] }), 201);
    ok(await call('PUT', `/household/fridge/${items.at(-1).id}`, { ...items.at(-1), expiresOn, estimated: false }));
  };
  const span = (from, to) => ({ startsOn: day(from), endsOn: day(to) });
  const needs = async (from = 0, to = 6) => ok(await call('POST', '/household/plan/needs', span(from, to))).needs;
  const save = (needed, items, more = {}, who) => call('POST', '/household/plan/list', { requestId: newKey(), name: 'Mua cho tuần này', startsOn: needed.startsOn, endsOn: needed.endsOn, stamp: needed.stamp, items, ...more }, who);
  return { user, call, all, line, cook, put, span, needs, save };
}
const kept = (rows) => rows.filter((r) => r.buy > 0).map((r) => ({ foodId: r.foodId, unitId: r.unitId, quantity: r.buy }));

test('FR-12: đủ các ví dụ nghiệm thu, 500 g cho 4 người nấu cho 6 thành 750 g', async () => {
  for (const [stock, expires, buy] of [[200, 9, 550], [749, 9, 1], [750, 9, 0], [750, -1, 750], [750, 2, 750]]) {
    const h = await home();
    await h.cook(5, 6, h.line('Thịt bò thăn', 500, 'g'));
    await h.put(h.line('Thịt bò thăn', stock, 'g'), day(expires));
    const { meals, rows } = await h.needs();
    assert.deepEqual([meals, rows.length, rows[0].need, rows[0].buy], [1, 1, 750, buy], `tủ ${stock} hạn ${expires}`);
  }
});

test('FR-12: lưu thành danh sách nháp, tủ và kế hoạch không đổi; vẫn mua món nhà đã đủ', async () => {
  const h = await home();
  await h.cook(1, 4, h.line('Tỏi', 3, 'củ'), h.line('Thịt bò thăn', 500, 'g'));
  await h.put(h.line('Tỏi', 6, 'củ'), day(30));
  const before = await h.all(), needs = await h.needs();
  const garlic = needs.rows.find((r) => r.buy === 0);
  assert.deepEqual([garlic.need, garlic.stock, garlic.full], [3, 6, 3]);
  const items = [...kept(needs.rows), { foodId: garlic.foodId, unitId: garlic.unitId, quantity: garlic.full }];
  const d = ok(await h.save(needs, items), 201);
  const list = d.lists.find((l) => l.id === d.listId);
  assert.deepEqual([list.status, list.fromPlan, list.name, list.startsOn, list.endsOn], ['draft', true, 'Mua cho tuần này', day(0), day(6)]);
  assert.deepEqual(list.items.map(({ foodId, unitId, quantity }) => ({ foodId, unitId, quantity })), items);
  assert.deepEqual([d.items, d.meals, d.recipes], [before.items, before.meals, before.recipes]);
  ok(await h.call('PUT', `/household/lists/${list.id}/status`, { status: 'shopping' }));
});

test('chỉ tính bữa trong những ngày đã chọn; báo có bữa nấu trước cùng dùng đồ trong tủ', async () => {
  const h = await home();
  await h.cook(1, 4, h.line('Thịt bò thăn', 500, 'g'));
  await h.cook(2, 4, h.line('Trứng gà', 4, 'quả'));
  await h.cook(4, 4, h.line('Thịt bò thăn', 300, 'g'));
  await h.put(h.line('Thịt bò thăn', 300, 'g'), day(9));
  let n = await h.needs(3, 5);
  assert.deepEqual([n.meals, n.earlier, n.rows.map((r) => r.buy)], [1, 1, [0]]);
  n = await h.needs(0, 5);
  assert.deepEqual([n.meals, n.earlier], [3, 0]);
  n = await h.needs(5, 6);
  assert.deepEqual([n.meals, n.rows], [0, []]);
});

test('ngày sai thì báo đúng ô', async () => {
  const h = await home();
  for (const [a, b, field] of [[-1, 3, 'startsOn'], [2, 1, 'endsOn'], [0, 14, 'endsOn']]) expectError(await h.call('POST', '/household/plan/needs', h.span(a, b)), 400, 'invalid', field);
  expectError(await h.call('POST', '/household/plan/needs', {}), 400, 'invalid', 'startsOn');
  ok(await h.call('POST', '/household/plan/needs', h.span(0, 13)));
});

test('có người đổi tủ hay kế hoạch lúc đang xem thì không lưu số cũ', async () => {
  const h = await home();
  await h.cook(1, 4, h.line('Thịt bò thăn', 500, 'g'));
  const old = await h.needs();
  await h.put(h.line('Thịt bò thăn', 100, 'g'), day(5));
  expectError(await h.save(old, kept(old.rows)), 409, 'plan_changed');
  assert.deepEqual((await h.all()).lists, []);
  const now = await h.needs();
  assert.equal(now.rows[0].buy, 400);
  await h.put(h.line('Trứng gà', 10, 'quả'), day(5)); // món không liên quan thì không phải xem lại
  ok(await h.save(now, kept(now.rows)), 201);
});

test('gửi lại cùng một mã không thành hai danh sách, kể cả khi tủ đã đổi giữa hai lần', async () => {
  const h = await home();
  await h.cook(1, 4, h.line('Thịt bò thăn', 500, 'g'));
  const n = await h.needs(), requestId = newKey(), items = kept(n.rows);
  const [a, b] = await Promise.all([h.save(n, items, { requestId }), h.save(n, items, { requestId })]);
  assert.equal(ok(a, 201).listId, ok(b, 201).listId);
  await h.put(h.line('Thịt bò thăn', 100, 'g'), day(5));
  assert.equal(ok(await h.save(n, items, { requestId }), 201).lists.length, 1);
});

test('không lưu dòng lạ, dòng lặp, số lượng sai, danh sách trống', async () => {
  const h = await home();
  await h.cook(1, 4, h.line('Thịt bò thăn', 500, 'g'));
  const n = await h.needs(), [beef] = kept(n.rows);
  for (const [items, field] of [[[], 'items'], [[beef, beef], 'items'], [[h.line('Trứng gà', 1, 'quả')], 'items'], [[null], 'items'], [[{ ...beef, quantity: 0 }], 'quantity']]) expectError(await h.save(n, items), 400, 'invalid', field);
  expectError(await h.save(n, [beef], { name: ' ' }), 400, 'invalid', 'name');
  assert.deepEqual((await h.all()).lists, []);
});

test('BR-08: thực phẩm đã ẩn mà công thức còn dùng thì vẫn mua được', async () => {
  const h = await home();
  const { catalog } = await h.all();
  const { food } = ok(await h.call('POST', '/household/foods', { name: 'Lá é', categoryId: catalog.categories[0].id, unitId: catalog.units.find((u) => u.name === 'bó').id }), 201);
  await h.cook(1, 4, { foodId: food.id, quantity: 1, unitId: food.unitId });
  await query('UPDATE foods SET hidden_at = now() WHERE id = $1', [food.id]);
  const n = await h.needs(), d = ok(await h.save(n, kept(n.rows)), 201);
  assert.equal(d.lists[0].items[0].foodId, food.id);
  assert.ok(d.catalog.foods.some((f) => f.id === food.id));
});

test('NFR-02: nhà khác không thấy, không lưu được từ kế hoạch của nhà này', async () => {
  const a = await home(), b = await home();
  await a.cook(1, 4, a.line('Thịt bò thăn', 500, 'g'));
  const n = await a.needs();
  assert.deepEqual([(await b.needs()).meals, (await b.needs()).rows], [0, []]);
  expectError(await a.save(n, kept(n.rows), {}, b.user), 409, 'plan_changed');
  for (const path of ['needs', 'list']) expectError(await s.call('POST', `/household/plan/${path}`, { body: {} }), 401, 'signed_out');
});

test('NFR-07: 42 bữa trong 14 ngày, tủ nhiều đồ, tính xong trong 3 giây', async () => {
  const h = await home(), { catalog } = await h.all(), pick = (i) => catalog.foods[i % catalog.foods.length];
  const recipes = [];
  for (let i = 0; i < 42; i++) {
    const ingredients = Array.from({ length: 15 }, (_, k) => pick(i * 7 + k)).map((f) => ({ foodId: f.id, quantity: 2, unitId: f.unitId }));
    recipes.push(ok(await h.call('POST', '/household/recipes', { requestId: newKey(), name: `Món ăn ${i}`, servings: 4, steps: '', ingredients }), 201).recipeId);
  }
  for (const [i, recipeId] of recipes.entries()) ok(await h.call('POST', '/household/meals', { requestId: newKey(), date: day(Math.floor(i / 3)), meal: ['breakfast', 'lunch', 'dinner'][i % 3], recipeId, servings: 6 }), 201);
  for (let k = 0; k < 5; k++) ok(await h.call('POST', '/household/fridge', { requestId: newKey(), items: Array.from({ length: 100 }, (_, i) => pick(i)).map((f) => ({ foodId: f.id, quantity: 1, unitId: f.unitId, location: 'cool' })) }), 201);
  const from = performance.now(), n = await h.needs(0, 13), took = performance.now() - from;
  console.log(`Tính 42 bữa: ${Math.round(took)} ms, ${n.rows.length} dòng`);
  assert.equal(n.meals, 42);
  assert.ok(took < 3000);
  const t = performance.now();
  ok(await h.save(n, kept(n.rows)), 201);
  console.log(`Lưu: ${Math.round(performance.now() - t)} ms`);
});
