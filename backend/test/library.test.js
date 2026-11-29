import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { one, query } from '../src/db/index.js';
import { today } from '../src/rules/expiry.js';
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
const newKey = () => `kho-gui-${++keys}`;

async function home({ admin = false } = {}) {
  const user = await s.newHousehold('Nhà thử');
  if (admin) await query("UPDATE users SET system_role = 'admin' WHERE id = $1", [user.id]);
  const call = (method, path, body, who = user) => s.call(method, path, { token: who.token, body });
  const all = async (who) => ok(await call('GET', '/household/data', undefined, who));
  const plan = (recipeId, more) => call('POST', '/household/meals', { requestId: newKey(), date: today(), meal: 'dinner', recipeId, servings: 4, ...more });
  return { user, call, all, plan };
}

test('kho có 30 công thức đủ loại món, món nào cũng có nguyên liệu trong danh mục và cách nấu', async () => {
  const { all } = await home();
  const { library, recipes, catalog } = await all();
  assert.deepEqual([library.length, recipes.length], [30, 0]);
  assert.deepEqual([...new Set(library.map((r) => r.kind))].sort(), ['light', 'main', 'onebowl', 'soup', 'vegetable']);
  const foods = new Set(catalog.foods.map((f) => f.id)), units = new Set(catalog.units.map((u) => u.id));
  for (const r of library) {
    assert.ok(r.ingredients.length >= 2 && r.steps.split('\n').length >= 3, r.name);
    assert.ok(r.ingredients.every((i) => foods.has(i.foodId) && units.has(i.unitId) && i.quantity > 0), r.name);
    assert.deepEqual([r.hidden, r.homes], [false, 0]);
  }
});

test('xếp được món có sẵn vào kế hoạch, đếm theo số nhà; nhà khác chỉ thấy con số', async () => {
  const a = await home(), b = await home(), c = await home();
  const pho = (await a.all()).library.find((r) => r.name === 'Phở bò');
  ok(await a.plan(pho.id), 201);
  ok(await a.plan(pho.id, { meal: 'lunch' }), 201);
  ok(await b.plan(pho.id), 201);
  const d = await c.all();
  assert.equal(d.library.find((r) => r.id === pho.id).homes, 2);
  assert.deepEqual(d.meals, []);
  ok(await a.call('POST', '/household/plan/needs', { startsOn: today(), endsOn: today() }));
});

test('gia đình không sửa, không xóa được công thức có sẵn; muốn đổi thì lưu thành bản của nhà', async () => {
  const { call, all } = await home();
  const r = (await all()).library[0];
  const body = { name: r.name, servings: r.servings, steps: r.steps, kind: r.kind, ingredients: r.ingredients };
  expectError(await call('PUT', `/household/recipes/${r.id}`, { ...body, version: r.version }), 404, 'recipe_gone');
  ok(await call('DELETE', `/household/recipes/${r.id}`));
  assert.equal((await all()).library.length, 30);
  const mine = ok(await call('POST', '/household/recipes', { requestId: newKey(), ...body, servings: 2 }), 201).recipes[0];
  assert.deepEqual([mine.name, mine.servings, mine.kind], [r.name, 2, 'main']);
  expectError(await call('POST', '/household/recipes', { requestId: newKey(), ...body, name: 'Khác', kind: 'lau' }), 400, 'invalid', 'kind');
});

test('yêu thích là của riêng từng người, bấm lại không sinh hai lần', async () => {
  const a = await home(), other = await home();
  const minh = await s.joinHousehold(a.user, 'Minh');
  const [x, y] = (await a.all()).library;
  const set = (id, favourite, who) => a.call('PUT', `/household/recipes/${id}/favourite`, { favourite }, who);
  ok(await set(x.id, true));
  ok(await set(x.id, true));
  assert.deepEqual(ok(await set(y.id, true)).favourites, [y.id, x.id]);
  assert.deepEqual((await a.all(minh)).favourites, []);
  assert.deepEqual(ok(await set(x.id, false)).favourites, [y.id]);
  expectError(await set(y.id, 'có'), 400, 'invalid', 'favourite');
  expectError(await set(999999, true), 404, 'recipe_gone');
  const mine = ok(await a.call('POST', '/household/recipes', { requestId: newKey(), name: 'Món nhà A', servings: 2, steps: '', ingredients: x.ingredients }), 201);
  expectError(await other.call('PUT', `/household/recipes/${mine.recipeId}/favourite`, { favourite: true }), 404, 'recipe_gone');
});

test('quản trị viên thêm, sửa, ẩn, xóa công thức có sẵn; đang có nhà dùng thì chỉ ẩn được', async () => {
  const boss = await home({ admin: true }), a = await home(), b = await home();
  const P = '/admin/recipes';
  expectError(await a.call('GET', P), 403, 'not_admin');
  const old = ok(await boss.call('GET', P)).recipes;
  assert.equal(old.length, 30);
  const { catalog } = await a.all();
  const own = ok(await a.call('POST', '/household/foods', { name: 'Lá giang', categoryId: catalog.categories[0].id, unitId: catalog.units[0].id }), 201).food;
  const body = { name: 'Gà nấu lá giang', servings: 4, steps: 'Nấu gà\nCho lá vào', kind: 'soup', ingredients: old[0].ingredients };
  expectError(await boss.call('POST', P, { ...body, ingredients: [{ foodId: own.id, quantity: 1, unitId: own.unitId }] }), 409, 'food_gone');
  let list = ok(await boss.call('POST', P, body), 201).recipes;
  const r = list.at(-1);
  assert.deepEqual([list.length, r.name, r.hidden, r.inUse], [31, body.name, false, false]);
  assert.match(expectError(await boss.call('POST', P, { ...body, name: ' gà nấu  LÁ giang' }), 409, 'duplicate', 'name'), /Đã có công thức/);
  list = ok(await boss.call('PUT', `${P}/${r.id}`, { ...body, servings: 6, version: 1 })).recipes;
  assert.deepEqual([list.at(-1).servings, list.at(-1).version], [6, 2]);
  expectError(await boss.call('PUT', `${P}/${r.id}`, { ...body, servings: 8, version: 1 }), 409, 'changed');

  ok(await a.plan(r.id), 201);
  assert.match(expectError(await boss.call('DELETE', `${P}/${r.id}`), 409, 'in_use'), /chỉ ẩn được/);
  ok(await boss.call('PUT', `${P}/${r.id}/hidden`, { hidden: true }));
  assert.ok((await a.all()).library.find((x) => x.id === r.id).hidden, 'nhà đã xếp vẫn thấy món trong kế hoạch');
  assert.equal((await b.all()).library.some((x) => x.id === r.id), false);
  expectError(await b.plan(r.id), 404, 'recipe_gone');
  assert.match(expectError(await boss.call('POST', P, body), 409, 'duplicate', 'name'), /đang ẩn/);
  await query('DELETE FROM meal_plans WHERE recipe_id = $1', [r.id]);
  assert.equal(ok(await boss.call('DELETE', `${P}/${r.id}`)).recipes.length, 30);
  expectError(await boss.call('DELETE', `${P}/${r.id}`), 404, 'recipe_gone');
  assert.equal((await one('SELECT count(*) AS n FROM recipe_ingredients WHERE recipe_id = $1', [r.id])).n, 0);
});
