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
  return r.error.message;
};
let keys = 0;
const newKey = () => `lan-gui-${++keys}`;
const R = '/household/recipes', M = '/household/meals';

/** Một nhà mới cho từng bài. `who` để gọi thay cho người khác trong nhà. */
async function home() {
  const user = await s.newHousehold('Nhà thử');
  const call = (method, path, body, who = user) => s.call(method, path, { token: who.token, body });
  const all = async () => ok(await call('GET', '/household/data'));
  const { catalog } = await all();
  const idOf = (rows, name) => rows.find((x) => x.name === name)?.id ?? assert.fail(`thiếu ${name}`);
  const line = (name, quantity, unit) => ({ foodId: idOf(catalog.foods, name), quantity, unitId: idOf(catalog.units, unit) });
  const beef = () => ({ name: 'Thịt bò xào hành tây', servings: 4, steps: 'Thái bò\nXào bò', ingredients: [line('Thịt bò thăn', 500, 'g'), line('Hành tây', 2, 'củ')] });
  const create = (more = {}, who) => call('POST', R, { requestId: newKey(), ...beef(), ...more }, who);
  /** Lưu một công thức, trả về bản đang có trên máy chủ. */
  const recipe = async (more) => {
    const d = ok(await create(more), 201);
    return d.recipes.find((r) => r.id === d.recipeId);
  };
  const add = (r, more = {}, who) => call('POST', M, { requestId: newKey(), date: today(), meal: 'dinner', recipeId: r.id, servings: 4, ...more }, who);
  const meal = async (r, more) => ok(await add(r, more), 201).meals.at(-1);
  return { user, call, all, idOf, catalog, line, beef, create, recipe, add, meal };
}

test('FR-10: lưu công thức đủ tên, số người, nguyên liệu theo thứ tự, cách nấu', async () => {
  const { recipe, line, beef } = await home();
  const r = await recipe({ name: '  Thịt bò   xào ', steps: ' 1. Thái bò\r\n\n2) Ướp 1.5 muỗng\n- Xào\n3 quả trứng ' });
  assert.deepEqual(r, { id: r.id, name: 'Thịt bò xào', servings: 4, steps: 'Thái bò\nƯớp 1.5 muỗng\nXào\n3 quả trứng', version: 1, kind: null, hidden: false, note: null, ingredients: beef().ingredients });
  assert.deepEqual((await recipe({ name: 'Món khác', steps: '', ingredients: [line('Hành tây', 0.5, 'củ'), line('Cà chua', 1, 'kg')] })).ingredients.map((i) => i.quantity), [0.5, 1]);
});

test('BR-01: dữ liệu sai thì báo đúng ô, không lưu gì', async () => {
  const { create, line, all, idOf, catalog } = await home();
  const meat = line('Thịt bò thăn', 500, 'g');
  for (const [more, code, field] of [
    [{ name: ' ' }, 'invalid', 'name'],
    [{ name: 'x'.repeat(101) }, 'invalid', 'name'],
    [{ servings: 0 }, 'invalid', 'servings'],
    [{ servings: 2.5 }, 'invalid', 'servings'],
    [{ servings: 101 }, 'invalid', 'servings'],
    [{ steps: 'a'.repeat(5001) }, 'invalid', 'steps'],
    [{ ingredients: [] }, 'invalid', 'ingredients'],
    [{ ingredients: 'thịt' }, 'invalid', 'ingredients'],
    [{ ingredients: [meat, meat] }, 'invalid', 'ingredients'],
    [{ ingredients: [{ ...meat, quantity: 0 }] }, 'invalid', 'quantity'],
    [{ ingredients: [{ ...meat, quantity: -1 }] }, 'invalid', 'quantity'],
    [{ ingredients: [{ ...meat, unitId: 9999 }] }, 'invalid', 'unitId'],
    [{ ingredients: [null] }, 'food_gone', undefined],
    [{ ingredients: [{ ...meat, foodId: 9999 }] }, 'food_gone', undefined],
    [{ ingredients: catalog.foods.slice(0, 51).map((f) => ({ foodId: f.id, quantity: 1, unitId: idOf(catalog.units, 'g') })) }, catalog.foods.length > 50 ? 'invalid' : null, undefined],
    [{ requestId: 'x' }, 'invalid', 'requestId'],
  ]) {
    if (!code) continue;
    const r = await create(more);
    assert.ok(r.status === 400 || r.status === 409, JSON.stringify(more).slice(0, 80));
    expectError(r, r.status, code, field);
  }
  assert.deepEqual((await all()).recipes, []);
});

test('tên trùng trong nhà thì báo ở ô tên, nhà khác thì được', async () => {
  const { recipe, create, call, beef } = await home();
  await recipe({ name: 'Canh chua' });
  assert.match(expectError(await create({ name: ' CANH  chua ' }), 409, 'duplicate', 'name'), /đã có công thức/);
  const other = await recipe({ name: 'Sườn ram' });
  expectError(await call('PUT', `${R}/${other.id}`, { ...beef(), name: 'canh chua', version: 1 }), 409, 'duplicate', 'name');
  const two = await Promise.all([create({ name: 'Gà hầm' }), create({ name: 'gà hầm' })]);
  assert.deepEqual(two.map((r) => r.status).sort(), [201, 409]);
  await (await home()).recipe({ name: 'Canh chua' });
});

test('gửi lại cùng một mã không tạo hai công thức, hai bữa', async () => {
  const { call, beef, all } = await home();
  const body = { requestId: newKey(), ...beef() };
  const [a, b] = await Promise.all([call('POST', R, body), call('POST', R, body)]);
  assert.equal(ok(a, 201).recipeId, ok(b, 201).recipeId);
  const plan = { requestId: newKey(), date: today(), meal: 'lunch', recipeId: a.data.recipeId, servings: 3 };
  await Promise.all([call('POST', M, plan), call('POST', M, plan)]);
  const d = ok(await call('POST', M, plan), 201);
  assert.equal(d.meals.length, 1);
  assert.equal((await all()).recipes.length, 1);
});

test('sửa công thức: bữa đã xếp dùng nguyên liệu mới, số người của bữa giữ nguyên; người lưu sau được báo', async () => {
  const { user, recipe, meal, call, beef, line } = await home();
  const minh = await s.joinHousehold(user, 'Minh');
  const r = await recipe();
  await meal(r, { servings: 6 });
  const mine = { ...beef(), servings: 2, ingredients: [line('Hành tây', 1, 'củ'), line('Thịt bò thăn', 300, 'g')], version: 1 };
  let d = ok(await call('PUT', `${R}/${r.id}`, mine));
  assert.deepEqual([d.recipes[0].servings, d.recipes[0].version, d.recipes[0].ingredients], [2, 2, mine.ingredients]);
  assert.equal(d.meals[0].servings, 6);
  ok(await call('PUT', `${R}/${r.id}`, mine)); // gửi lại vì không nghe được trả lời
  expectError(await call('PUT', `${R}/${r.id}`, { ...beef(), name: 'Tên của Minh', version: 1 }, minh), 409, 'changed');
  d = ok(await call('GET', '/household/data'));
  assert.deepEqual([d.recipes[0].name, d.recipes[0].version], ['Thịt bò xào hành tây', 2]);
});

test('xóa công thức thì món mất khỏi các bữa; hoàn tác thì trở lại; quá hạn thì thôi', async () => {
  const { recipe, meal, call, create, add, all, beef } = await home();
  const r = await recipe();
  const keep = await recipe({ name: 'Rau xào' });
  await meal(r, { date: addDays(today(), 2) });
  await meal(keep);
  let d = ok(await call('DELETE', `${R}/${r.id}`));
  assert.deepEqual([d.recipes.map((x) => x.name), d.meals.map((m) => m.recipeId)], [['Rau xào'], [keep.id]]);
  ok(await call('DELETE', `${R}/${r.id}`)); // gửi lại
  expectError(await call('PUT', `${R}/${r.id}`, { ...beef(), version: 1 }), 404, 'recipe_gone');
  expectError(await add(r), 404, 'recipe_gone');
  d = ok(await call('POST', `${R}/${r.id}/restore`));
  assert.deepEqual([d.recipes.length, d.meals.length], [2, 2]);
  ok(await call('POST', `${R}/${r.id}/restore`)); // gửi lại

  ok(await call('DELETE', `${R}/${r.id}`));
  ok(await create({ name: r.name }), 201);
  assert.match(expectError(await call('POST', `${R}/${r.id}/restore`), 409, 'duplicate'), /cùng tên/);
  ok(await call('DELETE', `${R}/${keep.id}`));
  await query("UPDATE recipes SET deleted_at = now() - INTERVAL '3 minutes' WHERE id = $1", [keep.id]);
  expectError(await call('POST', `${R}/${keep.id}/restore`), 404, 'undo_gone');
  await query("UPDATE recipes SET deleted_at = now() - INTERVAL '2 days' WHERE id = $1", [keep.id]);
  ok(await call('DELETE', `${R}/${r.id}`));
  assert.equal((await one('SELECT count(*) AS n FROM recipes WHERE id = $1', [keep.id])).n, 0, 'dọn hẳn công thức đã xóa lâu');
  assert.equal((await all()).recipes.length, 1);
});

test('BR-08: thực phẩm, đơn vị bị ẩn vẫn nằm trong công thức cũ và sửa tiếp được; công thức mới thì không chọn được', async () => {
  const { call, recipe, create, beef, line, idOf, catalog, all } = await home();
  const { food } = ok(await call('POST', '/household/foods', { name: 'Lá lốt', categoryId: catalog.categories[0].id, unitId: idOf(catalog.units, 'bó') }), 201);
  const leaf = { foodId: food.id, quantity: 1, unitId: food.unitId };
  const r = await recipe({ name: 'Bò lá lốt', ingredients: [line('Thịt bò thăn', 300, 'g'), leaf] });
  await query('UPDATE foods SET hidden_at = now() WHERE id = $1', [food.id]);
  await query('UPDATE units SET hidden_at = now() WHERE id = $1', [food.unitId]);
  try {
    assert.ok((await all()).catalog.foods.find((f) => f.id === food.id).hidden);
    const d = ok(await call('PUT', `${R}/${r.id}`, { ...beef(), name: 'Bò lá lốt', ingredients: [{ ...leaf, quantity: 2 }], version: 1 }));
    assert.deepEqual(d.recipes[0].ingredients, [{ ...leaf, quantity: 2 }]);
    expectError(await create({ ingredients: [leaf] }), 409, 'food_gone');
  } finally {
    await query('UPDATE units SET hidden_at = NULL WHERE id = $1', [food.unitId]);
  }
  await assert.rejects(query('DELETE FROM foods WHERE id = $1', [food.id]), { code: '23503' });
});

test('FR-11: dời một bữa sang ngày mai, đồ trong tủ và danh sách mua không đổi', async () => {
  const { call, recipe, meal, line, all } = await home();
  ok(await call('POST', '/household/fridge', { requestId: newKey(), items: [{ ...line('Thịt bò thăn', 700, 'g'), location: 'cool' }] }), 201);
  ok(await call('POST', '/household/lists', { requestId: newKey(), name: 'Đi chợ', startsOn: today(), endsOn: today() }), 201);
  const before = await all();
  const m = await meal(await recipe());
  const tomorrow = addDays(today(), 1);
  const d = ok(await call('PUT', `${M}/${m.id}`, { version: 1, date: tomorrow, servings: 5 }));
  assert.deepEqual(d.meals, [{ id: m.id, date: tomorrow, meal: 'dinner', recipeId: m.recipeId, servings: 5, version: 2, cooked: false }]);
  assert.deepEqual([d.items, d.lists, d.usual], [before.items, before.lists, before.usual]);
  ok(await call('PUT', `${M}/${m.id}`, { version: 1, date: tomorrow, servings: 5 })); // gửi lại
  const gone = ok(await call('DELETE', `${M}/${m.id}`));
  assert.deepEqual([gone.meals, gone.items], [[], before.items]);
  ok(await call('DELETE', `${M}/${m.id}`)); // gửi lại
  expectError(await call('PUT', `${M}/${m.id}`, { version: 2, date: tomorrow, servings: 5 }), 404, 'meal_gone');
});

test('một bữa xếp nhiều món; xếp hay dời trùng đúng món đó thì báo đã có', async () => {
  const { recipe, meal, add, call } = await home();
  const a = await recipe({ name: 'Canh chua' }), b = await recipe({ name: 'Rau xào' });
  await meal(a);
  await meal(b);
  await meal(a, { meal: 'lunch' });
  assert.match(expectError(await add(a), 409, 'meal_exists'), /Canh chua đã có trong bữa tối ngày/);
  const next = await meal(a, { date: addDays(today(), 1) });
  expectError(await call('PUT', `${M}/${next.id}`, { version: 1, date: today(), servings: 4 }), 409, 'meal_exists');
  const two = await Promise.all([add(b, { date: addDays(today(), 3) }), add(b, { date: addDays(today(), 3) })]);
  assert.deepEqual(two.map((r) => r.status).sort(), [201, 409]);
});

test('hai người cùng đổi một bữa: người sau được báo và thấy kế hoạch mới', async () => {
  const { user, recipe, meal, call } = await home();
  const minh = await s.joinHousehold(user, 'Minh');
  const m = await meal(await recipe());
  ok(await call('PUT', `${M}/${m.id}`, { version: 1, date: addDays(today(), 1), servings: 4 }));
  expectError(await call('PUT', `${M}/${m.id}`, { version: 1, date: addDays(today(), 2), servings: 4 }, minh), 409, 'changed');
  assert.equal(ok(await call('GET', '/household/data', undefined, minh)).meals[0].date, addDays(today(), 1));
});

test('ngày, bữa, số người sai thì báo; chỉ gửi kế hoạch 8 tuần gần đây trở đi', async () => {
  const { recipe, add, meal, all } = await home();
  const r = await recipe();
  for (const [more, field] of [
    [{ date: '2026-02-30' }, 'date'], [{ date: addDays(today(), -58) }, 'date'], [{ date: addDays(today(), 400) }, 'date'], //
    [{ meal: 'khuya' }, 'meal'], [{ servings: 0 }, 'servings'], [{ servings: '4' }, 'servings'],
  ]) expectError(await add(r, more), 400, 'invalid', field);
  expectError(await add({ id: 'x' }), 404, 'not_found');
  const old = await meal(r, { date: addDays(today(), -56) });
  assert.equal((await all()).meals.length, 1);
  await query('UPDATE meal_plans SET plan_date = $2 WHERE id = $1', [old.id, addDays(today(), -80)]);
  assert.equal((await all()).meals.length, 0);
});

test('NFR-02: nhà khác không xem, không đụng được công thức và kế hoạch', async () => {
  const a = await home(), b = await home();
  const r = await a.recipe(), m = await a.meal(r);
  const { food } = ok(await a.call('POST', '/household/foods', { name: 'Món riêng nhà A', categoryId: a.catalog.categories[0].id, unitId: a.idOf(a.catalog.units, 'g') }), 201);
  assert.deepEqual([(await b.all()).recipes, (await b.all()).meals], [[], []]);
  expectError(await b.call('PUT', `${R}/${r.id}`, { ...b.beef(), version: 1 }), 404, 'recipe_gone');
  expectError(await b.call('POST', `${R}/${r.id}/restore`), 404, 'undo_gone');
  expectError(await b.add(r), 404, 'recipe_gone');
  expectError(await b.call('PUT', `${M}/${m.id}`, { version: 1, date: today(), servings: 9 }), 404, 'meal_gone');
  expectError(await b.create({ ingredients: [{ foodId: food.id, quantity: 1, unitId: food.unitId }] }), 409, 'food_gone');
  ok(await b.call('DELETE', `${R}/${r.id}`));
  ok(await b.call('DELETE', `${M}/${m.id}`));
  const d = await a.all();
  assert.deepEqual([d.recipes, d.meals], [[r], [m]]);
  for (const [method, path] of [['POST', R], ['PUT', `${R}/1`], ['DELETE', `${R}/1`], ['POST', M], ['PUT', `${M}/1`], ['DELETE', `${M}/1`]]) {
    expectError(await s.call(method, path, { body: {} }), 401, 'signed_out');
  }
});
