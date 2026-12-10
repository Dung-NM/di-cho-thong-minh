import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { query } from '../src/db/index.js';
import { noteError, p95, report, resetMetrics } from '../src/lib/metrics.js';
import { today } from '../src/rules/expiry.js';
import { startServer } from './support.js';

let s, admin;
before(async () => {
  s = await startServer();
  admin = await s.newUser('Quản trị');
  await query("UPDATE users SET system_role = 'admin' WHERE id = $1", [admin.id]);
});
after(() => s.stop());

const ok = (r, status = 200) => {
  assert.equal(r.status, status, JSON.stringify(r.error));
  return r.data;
};
const refused = (r, status, code) => assert.deepEqual([r.status, r.error?.code], [status, code], JSON.stringify(r));
const as = (who) => (method, path, body) => s.call(method, path, { token: who.token, body });
const asAdmin = (...args) => as(admin)(...args);
const find = async (q) => ok(await asAdmin('GET', `/admin/users?q=${encodeURIComponent(q)}`)).users;
let keys = 0;
const key = () => `quan-tri-${++keys}`;

test('chỉ quản trị viên vào được', async () => {
  const lan = await s.newUser();
  for (const [method, path] of [['GET', '/admin/users'], ['POST', '/admin/users'], ['DELETE', `/admin/users/${admin.id}`], ['PUT', `/admin/users/${admin.id}/locked`], ['GET', '/admin/reviews'], ['PUT', '/admin/reviews/food/1'], ['GET', '/admin/health']]) {
    refused(await as(lan)(method, path, method === 'GET' ? undefined : {}), 403, 'not_admin');
    refused(await s.call(method, path), 401, 'signed_out');
  }
});

test('tạo tài khoản: chủ email tự đặt mật khẩu bằng mã gửi về', async () => {
  const email = 'moi@example.com';
  ok(await asAdmin('POST', '/admin/users', { name: 'Người mới', email }), 201);
  refused(await asAdmin('POST', '/admin/users', { name: 'Trùng', email: 'MOI@example.com' }), 409, 'email_taken');
  refused(await asAdmin('POST', '/admin/users', { name: '', email: 'x@example.com' }), 400, 'invalid');
  const [u] = await find('MOI@');
  assert.deepEqual([u.name, u.verified, u.locked, u.isAdmin, u.household], ['Người mới', false, false, false, null]);
  ok(await s.call('POST', '/auth/reset', { body: { email, code: s.lastCode(email, 'reset'), password: 'matkhau456' } }));
  ok(await s.call('POST', '/auth/login', { body: { email, password: 'matkhau456' } }));
  assert.equal((await find(email))[0].verified, true);
});

test('tìm theo tên có dấu, ký tự đặc biệt không thành phép khớp; lọc theo trạng thái', async () => {
  const { email } = await s.newUser('Ánh Nguyệt');
  assert.deepEqual((await find('ánh ng')).map((u) => u.email), [email]);
  assert.deepEqual(await find('%'), []);
  const all = ok(await asAdmin('GET', '/admin/users'));
  assert.equal(all.total, all.users.length);
  assert.ok(!JSON.stringify(all).includes('password'));
  ok(await asAdmin('POST', '/admin/users', { name: 'Chưa xác minh', email: 'cxm@example.com' }), 201);
  assert.ok(ok(await asAdmin('GET', '/admin/users?state=unverified')).users.every((u) => !u.verified));
});

test('khóa thì bị đăng xuất ngay, mở khóa thì vào lại được', async () => {
  const lan = await s.newUser(), login = () => s.call('POST', '/auth/login', { body: { email: lan.email, password: 'matkhau123' } });
  ok(await asAdmin('PUT', `/admin/users/${lan.id}/locked`, { locked: true }));
  refused(await as(lan)('GET', '/me'), 401, 'signed_out');
  refused(await login(), 403, 'locked');
  assert.deepEqual(ok(await asAdmin('GET', '/admin/users?state=locked')).users.map((u) => u.id), [lan.id]);
  ok(await asAdmin('PUT', `/admin/users/${lan.id}/locked`, { locked: false }));
  refused(await as(lan)('GET', '/me'), 401, 'signed_out'); // phiên cũ đã bỏ hẳn
  ok(await login());
});

test('đổi tên giữ phiên; đổi email thì phải xác minh lại và đăng xuất mọi máy', async () => {
  const lan = await s.newUser(), other = await s.newUser('Hoa');
  ok(await asAdmin('PUT', `/admin/users/${lan.id}`, { name: 'Lan Anh', email: lan.email }));
  assert.equal(ok(await as(lan)('GET', '/me')).me.name, 'Lan Anh');
  refused(await asAdmin('PUT', `/admin/users/${lan.id}`, { name: 'Lan', email: other.email }), 409, 'email_taken');
  ok(await asAdmin('PUT', `/admin/users/${lan.id}`, { name: 'Lan', email: 'lan.moi@example.com' }));
  refused(await as(lan)('GET', '/me'), 401, 'signed_out');
  refused(await s.call('POST', '/auth/login', { body: { email: 'lan.moi@example.com', password: 'matkhau123' } }), 403, 'unverified');
});

test('không tự khóa, tự xóa; không đụng tới quản trị viên khác', async () => {
  const boss = await s.newUser('Quản trị hai');
  await query("UPDATE users SET system_role = 'admin' WHERE id = $1", [boss.id]);
  for (const [who, code] of [[admin, 'is_self'], [boss, 'is_admin']]) {
    const status = code === 'is_self' ? 409 : 403;
    refused(await asAdmin('PUT', `/admin/users/${who.id}/locked`, { locked: true }), status, code);
    refused(await asAdmin('DELETE', `/admin/users/${who.id}`), status, code);
    refused(await asAdmin('PUT', `/admin/users/${who.id}`, { name: 'X', email: 'khac@example.com' }), status, code);
  }
  refused(await asAdmin('DELETE', '/admin/users/999999'), 404, 'not_found');
});

test('xóa chủ hộ thì người vào sớm nhất thay; dữ liệu của nhà còn nguyên; người cuối cùng bị xóa thì nhà mất', async () => {
  const lan = await s.newHousehold('Nhà sẽ đổi chủ'), minh = await s.joinHousehold(lan), hoa = await s.joinHousehold(lan, 'Hoa');
  const { catalog } = ok(await as(lan)('GET', '/household/data')), food = catalog.foods[0];
  ok(await as(lan)('POST', '/household/fridge', { requestId: key(), items: [{ foodId: food.id, quantity: 1, unitId: food.unitId, location: 'cool' }] }), 201);
  const { food: own } = ok(await as(lan)('POST', '/household/foods', { name: 'Món của Lan', categoryId: food.categoryId, unitId: food.unitId }), 201);
  const recipe = { requestId: key(), name: 'Món nhà Lan', servings: 2, steps: 'Nấu', ingredients: [{ foodId: own.id, quantity: 1, unitId: own.unitId }] };
  ok(await as(lan)('POST', '/household/recipes', recipe), 201);
  ok(await as(lan)('PUT', '/household/eating', { allergies: ['peanut'], diet: null, avoid: [food.id], taste: '' }));
  assert.deepEqual((await find(lan.email)).map((u) => [u.household, u.isOwner, u.householdSize]), [['Nhà sẽ đổi chủ', true, 3]]);

  ok(await asAdmin('DELETE', `/admin/users/${lan.id}`));
  assert.deepEqual(await find(lan.email), []);
  const { household } = ok(await as(minh)('GET', '/me'));
  assert.deepEqual([household.isOwner, household.members.map((m) => m.id)], [true, [minh.id, hoa.id]]);
  const left = ok(await as(minh)('GET', '/household/data'));
  assert.deepEqual([left.items.length, left.recipes.length], [1, 1]);

  ok(await asAdmin('DELETE', `/admin/users/${hoa.id}`));
  ok(await asAdmin('DELETE', `/admin/users/${minh.id}`));
  for (const table of ['households', 'foods', 'recipes', 'fridge_items']) {
    const column = table === 'households' ? 'id' : 'household_id';
    assert.deepEqual(await query(`SELECT 1 FROM ${table} WHERE ${column} = $1`, [household.id]), [], table);
  }
});

test('duyệt nội dung: thấy món và công thức mới, không thấy nhà nào nhập; sửa, duyệt, ẩn', async () => {
  const lan = await s.newHousehold('Nhà bí mật'), call = as(lan);
  const { catalog } = ok(await call('GET', '/household/data'));
  const beef = catalog.foods.find((f) => f.name === 'Thịt bò thăn'), spice = catalog.categories.find((c) => c.name === 'Gia vị');
  const { food } = ok(await call('POST', '/household/foods', { name: 'Muoi hong', categoryId: beef.categoryId, unitId: beef.unitId }), 201);
  const body = { name: 'Bò kho', servings: 2, steps: '', ingredients: [{ foodId: beef.id, quantity: 5000, unitId: beef.unitId }] };
  const { recipeId } = ok(await call('POST', '/household/recipes', { requestId: key(), ...body }), 201);

  const reviews = async (state) => ok(await asAdmin('GET', `/admin/reviews?state=${state}`));
  const seen = await reviews('new');
  assert.ok(!JSON.stringify(seen).includes('Nhà bí mật') && !JSON.stringify(seen).includes(lan.email));
  const dish = seen.items.find((i) => i.type === 'recipe' && i.id === recipeId);
  assert.deepEqual(dish.doubts, ['Chưa có cách nấu', 'Thịt bò thăn: 5.000 g cho 2 người là nhiều bất thường']);
  assert.deepEqual(dish.ingredients, [{ name: 'Thịt bò thăn', quantity: 5000, unit: 'g' }]);
  assert.equal(seen.counts.new, seen.items.length);

  // Món: sửa cho đúng rồi duyệt.
  const foodPath = `/admin/reviews/food/${food.id}`;
  refused(await asAdmin('PUT', foodPath, { state: 'ok', name: 'Muối hồng', categoryId: 999 }), 400, 'invalid');
  refused(await asAdmin('PUT', `/admin/reviews/food/${beef.id}`, { state: 'hidden' }), 404, 'not_found'); // món của danh mục chung sửa ở chỗ khác
  refused(await asAdmin('PUT', `/admin/reviews/units/1`, { state: 'ok' }), 404, 'not_found');
  ok(await asAdmin('PUT', foodPath, { state: 'ok', name: 'Muối hồng', categoryId: spice.id }));
  const mine = async () => ok(await call('GET', '/household/data')).catalog.foods.find((f) => f.id === food.id);
  assert.deepEqual([(await mine()).name, (await mine()).categoryId], ['Muối hồng', spice.id]);
  ok(await asAdmin('PUT', foodPath, { state: 'hidden' }));
  assert.equal(await mine(), undefined);
  refused(await call('POST', '/household/foods', { name: 'Muối hồng', categoryId: spice.id, unitId: beef.unitId }), 409, 'food_hidden');

  // Công thức: ẩn phải có lý do; nhà vẫn thấy để sửa, nhưng không xếp vào kế hoạch được.
  const path = `/admin/reviews/recipe/${recipeId}`;
  refused(await asAdmin('PUT', path, { state: 'hidden', version: dish.version, note: ' ' }), 400, 'invalid');
  refused(await asAdmin('PUT', path, { state: 'ok', version: 99 }), 409, 'changed');
  ok(await asAdmin('PUT', path, { state: 'hidden', version: dish.version, note: 'Lượng thịt quá lớn' }));
  const ours = async () => ok(await call('GET', '/household/data')).recipes[0];
  assert.deepEqual([(await ours()).hidden, (await ours()).note], [true, 'Lượng thịt quá lớn']);
  refused(await call('POST', '/household/meals', { requestId: key(), date: today(), meal: 'lunch', servings: 2, recipeId }), 409, 'recipe_hidden');

  const fixed = await call('PUT', `/household/recipes/${recipeId}`, { ...body, version: dish.version, steps: 'Kho nhỏ lửa', ingredients: [{ ...body.ingredients[0], quantity: 500 }] });
  assert.deepEqual([ok(fixed).recipes[0].hidden, fixed.data.recipes[0].note], [false, null]);
  const again = (await reviews('new')).items.find((i) => i.type === 'recipe' && i.id === recipeId);
  assert.deepEqual([again.state, again.doubts], ['new', []]);
  ok(await asAdmin('PUT', path, { state: 'ok', version: again.version }));
  ok(await call('POST', '/household/meals', { requestId: key(), date: today(), meal: 'lunch', servings: 2, recipeId }), 201);
  assert.ok((await reviews('ok')).items.some((i) => i.type === 'recipe' && i.id === recipeId));
});

test('sửa công thức có sẵn không đụng tới trạng thái ẩn của nó', async () => {
  const [r] = ok(await asAdmin('GET', '/admin/recipes')).recipes;
  ok(await asAdmin('PUT', `/admin/recipes/${r.id}/hidden`, { hidden: true }));
  const { recipes } = ok(await asAdmin('PUT', `/admin/recipes/${r.id}`, { ...r, name: 'Tên mới' }));
  assert.equal(recipes.find((x) => x.id === r.id).hidden, true);
});

test('hiệu suất: đếm theo mẫu đường dẫn, p95 đúng, lỗi không kèm dữ liệu người dùng', async () => {
  assert.equal(p95([]), 0);
  assert.equal(p95(Array.from({ length: 100 }, (_, i) => i + 1)), 95);
  resetMetrics();
  ok(await asAdmin('GET', '/admin/users?q=bimat'));
  ok(await asAdmin('GET', '/admin/users'));
  await s.call('GET', '/khong-co');
  await s.call('PUT', '/admin/users/12345', { token: admin.token, body: {} });
  noteError(Object.assign(new Error('bimat@example.com'), { code: 'XX000' }), { method: 'GET', route: { path: '/me' } });
  const h = ok(await asAdmin('GET', '/admin/health'));
  const row = (route) => h.routes.find((r) => r.route === route);
  assert.equal(row('GET /admin/users').count, 2);
  assert.equal(row('PUT /admin/users/:id').count, 1);
  assert.deepEqual([h.count, h.failed, h.errors.length], [3, 0, 1]);
  assert.deepEqual([h.errors[0].route, h.errors[0].kind], ['GET /me', 'Error XX000']);
  assert.ok(!JSON.stringify(h).includes('bimat'));
  assert.ok(h.totals.users > 0 && h.totals.bytes > 0 && h.memory > 0 && h.average <= h.routes[0].max);
  assert.equal(report().routes.at(-1).count, 1);
});
