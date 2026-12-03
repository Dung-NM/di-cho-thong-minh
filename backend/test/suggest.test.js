import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { addDays, today } from '../src/rules/expiry.js';
import { buildMenu, rankRecipes } from '../src/rules/suggest.js';
import { startServer } from './support.js';

const units = new Map([[1, { id: 1, kind: 'mass', factor: 1 }], [6, { id: 6, kind: 'count', factor: null }]]);
const foods = new Map([
  [1, { conversions: [] }], [2, { conversions: [] }], [3, { conversions: [{ unitId: 6, kind: 'mass', factor: 150 }] }], [4, { conversions: [] }],
  [9, { conversions: [], spice: true }],
].map(([id, f]) => [id, { spice: false, ...f }]));
const kitchen = { units, foods };
const dish = (id, name, kind, ...ingredients) => ({ id, name, kind, servings: 4, ingredients: ingredients.map(([foodId, quantity, unitId = 1]) => ({ foodId, quantity, unitId })) });
const lot = (foodId, quantity, left = null, unitId = 1) => ({ foodId, quantity, unitId, expiresOn: left === null ? null : addDays('2026-12-27', left) });
const rank = (recipes, stock, more) => rankRecipes({ recipes, stock, kitchen, servings: 4, on: '2026-12-27', warnDays: 3, ...more });

test('xếp hạng: đủ đồ trước, rồi món dùng đồ sắp hết hạn, rồi món có sẵn nhiều; gia vị không tính là thiếu', () => {
  const recipes = [dish(1, 'Có ít', 'main', [1, 500], [4, 500]), dish(2, 'Sắp hết hạn', 'main', [2, 200], [4, 500]), dish(3, 'Đủ đồ', 'main', [1, 200], [9, 10]), dish(4, 'Không có gì', 'main', [4, 100], [9, 10])];
  const stock = [lot(1, 300, 9), lot(2, 100, 1), lot(9, 5)];
  assert.deepEqual(rank(recipes, stock), [
    { recipeId: 3, missing: [], spices: [9], expiring: [] },
    { recipeId: 2, missing: [2, 4], spices: [], expiring: [2] },
    { recipeId: 1, missing: [1, 4], spices: [], expiring: [] },
  ]);
  assert.deepEqual(rank(recipes, stock, { servings: 8 }).find((r) => r.recipeId === 3).missing, [1]); // đông người hơn thì thiếu
});

test('BR-02, BR-05: đồ quá hạn không tính, khác đơn vị thì quy đổi, không quy đổi được thì coi như không có', () => {
  const r = [dish(1, 'Hành', 'main', [3, 2, 6])];
  assert.deepEqual(rank(r, [lot(3, 300)])[0].missing, []);
  assert.deepEqual(rank(r, [lot(3, 300, -1)]), []);
  assert.deepEqual(rank([dish(1, 'Thịt', 'main', [1, 100])], [lot(1, 2, null, 6)]), []);
});

test('thực đơn: không lặp món, đủ loại món, đồ sắp hết hạn dùng trước, không dùng một món đồ hai lần', () => {
  const recipes = [dish(1, 'Thịt A', 'main', [1, 400]), dish(2, 'Thịt B', 'main', [1, 400]), dish(3, 'Đậu', 'main', [2, 300]), dish(4, 'Rau', 'vegetable', [4, 100]), dish(5, 'Canh', 'soup', [3, 1, 6])];
  const slots = [0, 1, 2].map((d) => ({ date: addDays('2026-12-27', d), meal: 'dinner' }));
  const build = (more) => buildMenu({ recipes, stock: [lot(1, 400, 9), lot(2, 300, 1), lot(4, 100, 8)], kitchen, servings: 4, slots, dishes: 2, warnDays: 3, ...more });
  const menu = build();
  assert.deepEqual(menu.map((m) => [m.date.slice(8), m.recipeId]), [['27', 3], ['27', 4], ['28', 1], ['28', 5], ['29', 2]]); // hết rau và canh thì để trống
  assert.equal(new Set(menu.map((m) => m.recipeId)).size, menu.length);
  assert.deepEqual(build({ recent: new Set([3]) })[0].recipeId, 1); // vừa nấu gần đây thì lùi lại
  assert.deepEqual(build(), menu);
  // Bữa đã xếp dùng hết đậu từ trước nên đậu không còn được ưu tiên.
  assert.notEqual(build({ planned: [{ date: '2026-12-27', servings: 4, recipe: recipes[2] }] })[0].recipeId, 3);
});

let s;
before(async () => {
  s = await startServer();
});
after(() => s.stop());
const ok = (r, status = 200) => {
  assert.equal(r.status, status, JSON.stringify(r.error));
  return r.data;
};

test('gợi ý và thực đơn với kho công thức thật: chỉ điền bữa trống, chỉ lưu món đã chọn, gửi lại không xếp hai lần', async () => {
  const user = await s.newHousehold('Nhà thử');
  const call = (method, path, body) => s.call(method, path, { token: user.token, body });
  const start = ok(await call('GET', '/household/data'));
  assert.deepEqual(start.suggestions, []);
  const id = (name) => start.catalog.foods.find((f) => f.name === name).id, gram = start.catalog.units.find((u) => u.name === 'g').id;
  const full = ok(await call('POST', '/household/fridge', { requestId: 'cat-vao-1', items: [{ foodId: id('Cà chua'), quantity: 600, unitId: gram, location: 'cool' }, { foodId: id('Trứng gà'), quantity: 10, unitId: start.catalog.foods.find((f) => f.name === 'Trứng gà').unitId, location: 'cool' }] }), 201);
  assert.ok(full.suggestions.length > 0);
  const names = new Map(full.library.map((r) => [r.id, r]));
  assert.ok(full.suggestions.every((x) => names.get(x.recipeId)));

  const soup = full.library.find((r) => r.kind === 'soup');
  ok(await call('POST', '/household/meals', { requestId: 'xep-bua-1', date: today(), meal: 'dinner', recipeId: soup.id, servings: 2 }), 201);
  const ask = { startsOn: today(), days: 3, meals: ['dinner', 'breakfast'], dishes: 3, servings: 2 };
  const t = performance.now();
  const menu = ok(await call('POST', '/household/menu', ask));
  assert.ok(performance.now() - t < 2000);
  assert.equal(menu.full, false);
  assert.equal(menu.dishes.filter((d) => d.date === today() && d.meal === 'dinner').length, 0);
  assert.equal(menu.dishes.length, 3 + 2 * 3);
  assert.ok(menu.dishes.every((d) => d.recipeId !== soup.id && d.others.length > 0));
  const dinner = menu.dishes.filter((d) => d.meal === 'dinner' && d.date === addDays(today(), 1)).map((d) => names.get(d.recipeId).kind);
  assert.deepEqual(dinner, ['main', 'vegetable', 'soup']);
  assert.deepEqual(ok(await call('GET', '/household/data')).meals.length, 1); // xem gợi ý thì chưa đổi gì

  const save = { requestId: 'luu-thuc-don', servings: 2, items: menu.dishes.slice(0, 4).map(({ date, meal, recipeId }) => ({ date, meal, recipeId })) };
  const saved = ok(await call('POST', '/household/menu/save', save), 201);
  assert.deepEqual([saved.added, saved.meals.length], [4, 5]);
  assert.equal(ok(await call('POST', '/household/menu/save', save), 201).meals.length, 5);
  assert.equal(ok(await call('POST', '/household/menu/save', { ...save, requestId: 'luu-lan-hai' }), 201).added, 0);

  for (const [more, field] of [[{ days: 8 }, 'days'], [{ meals: [] }, 'meals'], [{ dishes: 4 }, 'dishes'], [{ startsOn: addDays(today(), -1) }, 'startsOn']]) {
    const r = await call('POST', '/household/menu', { ...ask, ...more });
    assert.deepEqual([r.status, r.error?.field], [400, field]);
  }
  assert.deepEqual(ok(await call('POST', '/household/menu', { ...ask, days: 1, meals: ['dinner'] })), { full: true, dishes: [] });
});
