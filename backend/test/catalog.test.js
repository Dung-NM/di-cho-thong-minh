import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { one, query } from '../src/db/index.js';
import { estimateExpiry, needsExpiry } from '../src/rules/expiry.js';
import { startServer } from './support.js';

let s, admin, lan, minh, homeB;
const expectError = (r, status, code, field) => {
  assert.equal(r.status, status, JSON.stringify(r));
  assert.equal(r.error.code, code);
  if (field !== undefined) assert.equal(r.error.field, field);
  return r.error.message;
};
const ok = (r, status = 200) => {
  assert.equal(r.status, status, JSON.stringify(r));
  return r.data;
};
const as = (user) => (method, path, body) => s.call(method, path, { token: user.token, body });
const byName = (rows, name) => rows.find((x) => x.name === name);
let ad; // gọi máy chủ bằng tài khoản quản trị
const catalog = async () => ok(await ad('GET', '/admin/catalog'));
const seen = async (user) => ok(await as(user)('GET', '/household/catalog'));
const noDays = { cool: null, freezer: null, pantry: null };

before(async () => {
  s = await startServer();
  admin = await s.newUser('Quản trị');
  await query("UPDATE users SET system_role = 'admin' WHERE id = $1", [admin.id]);
  ad = as(admin);
  lan = await s.newHousehold('Nhà A');
  minh = await s.joinHousehold(lan, 'Minh');
  homeB = await s.newHousehold('Nhà B');
});
after(() => s.stop());

test('danh mục có sẵn đủ 12 đơn vị, 7 loại, 50 món', async () => {
  const c = await catalog();
  assert.deepEqual([c.units.length, c.categories.length, c.foods.length], [12, 7, 109]);
  assert.deepEqual(c.units.slice(0, 2).map((u) => [u.name, u.kind, u.factor, u.isBase]), [['g', 'mass', 1, true], ['kg', 'mass', 1000, false]]);
  const onion = byName(c.foods, 'Hành tây');
  assert.deepEqual(onion.own, { needsExpiry: true, days: { cool: 60, freezer: 300, pantry: 30 } });
  assert.deepEqual(onion.conversions, [{ unitId: byName(c.units, 'củ').id, kind: 'mass', factor: 150 }]);
  assert.equal(byName(c.foods, 'Thịt bò thăn').own, null);
  assert.equal(byName(c.categories, 'Gia vị').needsExpiry, false);
  for (const f of c.foods) assert.ok(f.art ?? c.categories.find((x) => x.id === f.categoryId).art, f.name);
});

test('chỉ quản trị viên xem đủ và sửa được danh mục chung', async () => {
  const id = byName((await catalog()).foods, 'Gừng').id;
  const tries = [['GET', '/admin/catalog'], ['POST', '/admin/foods', { name: 'X' }], ['PUT', `/admin/foods/${id}`, { name: 'X' }], ['PUT', `/admin/foods/${id}/hidden`, { hidden: true }], ['DELETE', `/admin/foods/${id}`], ['POST', '/admin/units', {}], ['DELETE', '/admin/categories/1']];
  for (const [m, p, b] of tries) {
    expectError(await as(lan)(m, p, b), 403, 'not_admin');
    assert.equal((await s.call(m, p, { body: b })).status, 401);
  }
  assert.equal(byName((await seen(lan)).foods, 'Gừng').id, id);
});

test('bỏ quyền quản trị thì mất quyền ngay', async () => {
  const u = await s.newUser();
  await query("UPDATE users SET system_role = 'admin' WHERE id = $1", [u.id]);
  ok(await as(u)('GET', '/admin/catalog'));
  await query("UPDATE users SET system_role = 'user' WHERE id = $1", [u.id]);
  expectError(await as(u)('GET', '/admin/catalog'), 403, 'not_admin');
});

test('thêm và sửa thực phẩm: quy đổi riêng, số ngày riêng', async () => {
  let c = await catalog();
  const veg = byName(c.categories, 'Rau củ').id, cu = byName(c.units, 'củ').id, g = byName(c.units, 'g').id;
  const body = { name: '  Su   hào ', categoryId: veg, unitId: cu, conversion: { kind: 'mass', factor: 250 }, own: { needsExpiry: true, days: { cool: 10, freezer: null, pantry: 4 } } };
  c = ok(await ad('POST', '/admin/foods', body), 201);
  let f = byName(c.foods, 'Su hào');
  assert.deepEqual([f.own.days, f.conversions, f.inUse, f.location], [{ cool: 10, freezer: null, pantry: 4 }, [{ unitId: cu, kind: 'mass', factor: 250 }], false, 'cool']);
  c = ok(await ad('PUT', `/admin/foods/${f.id}`, { name: 'Su hào', categoryId: veg, unitId: cu, conversion: null, own: { needsExpiry: false } }));
  f = byName(c.foods, 'Su hào');
  assert.deepEqual([f.own, f.conversions], [{ needsExpiry: false, days: noDays }, []]);
  c = ok(await ad('PUT', `/admin/foods/${f.id}`, { name: 'Su hào', categoryId: veg, unitId: g, conversion: { kind: 'mass', factor: 5 }, own: null }));
  f = byName(c.foods, 'Su hào');
  assert.deepEqual([f.own, f.conversions], [null, []], 'đơn vị khối lượng không có quy đổi riêng');
  assert.equal(byName(c.foods, 'Su hào').categoryId, veg);
});

test('dữ liệu sai bị chặn và chỉ đúng ô', async () => {
  const c = await catalog();
  const categoryId = c.categories[0].id, unitId = byName(c.units, 'củ').id;
  const food = (o) => ad('POST', '/admin/foods', { name: 'Món thử', categoryId, unitId, ...o });
  expectError(await food({ name: ' ' }), 400, 'invalid', 'name');
  expectError(await food({ name: 'a'.repeat(81) }), 400, 'invalid', 'name');
  expectError(await food({ categoryId: 999 }), 400, 'invalid', 'categoryId');
  expectError(await food({ unitId: '1; DROP TABLE foods' }), 400, 'invalid', 'unitId');
  for (const factor of [0, -1, 0.00001, 2e6, null, '150']) expectError(await food({ conversion: { kind: 'mass', factor } }), 400, 'invalid', 'conversion');
  for (const cool of [0, -3, 1.5, 4000, '3']) expectError(await food({ own: { needsExpiry: true, days: { cool } } }), 400, 'invalid', 'days');
  expectError(await ad('POST', '/admin/units', { name: 'tạ', kind: 'mass', factor: 0 }), 400, 'invalid', 'factor');
  expectError(await ad('POST', '/admin/units', { name: 'tạ', kind: 'xyz', factor: 1 }), 400, 'invalid', 'kind');
  expectError(await ad('POST', '/admin/categories', { name: 'Bánh', needsExpiry: 'có' }), 400, 'invalid', 'needsExpiry');
  assert.equal(byName((await catalog()).foods, 'Món thử'), undefined);
});

test('trùng tên không tạo thêm, kể cả khác chữ hoa có dấu; món đang ẩn thì chỉ ra', async () => {
  const c = await catalog();
  const base = { categoryId: c.categories[0].id, unitId: c.units[0].id };
  assert.match(expectError(await ad('POST', '/admin/foods', { ...base, name: 'ĐẬU PHỤ' }), 409, 'duplicate', 'name'), /“Đậu phụ”/);
  const ginger = byName(c.foods, 'Gừng').id;
  ok(await ad('PUT', `/admin/foods/${ginger}/hidden`, { hidden: true }));
  assert.match(expectError(await ad('POST', '/admin/foods', { ...base, name: 'gừng' }), 409, 'duplicate', 'name'), /đang ẩn/);
  ok(await ad('PUT', `/admin/foods/${ginger}/hidden`, { hidden: false }));
  expectError(await ad('POST', '/admin/units', { name: 'KG', kind: 'count' }), 409, 'duplicate', 'name');
  expectError(await ad('PUT', `/admin/categories/${c.categories[1].id}`, { name: 'gia vị', needsExpiry: false }), 409, 'duplicate', 'name');
  const both = await Promise.all([1, 2].map(() => ad('POST', '/admin/foods', { ...base, name: 'Củ dền' })));
  assert.deepEqual(both.map((r) => r.status).sort(), [201, 409], 'bấm Lưu hai lần liền chỉ ra một món');
});

test('BR-08: đang được dùng thì không xóa được, chỉ ẩn; hiện lại được', async () => {
  let c = await catalog();
  const beef = byName(c.foods, 'Cam sành'), kg = byName(c.units, 'kg'), meat = byName(c.categories, 'Trái cây');
  const { household_id: h } = await one('SELECT household_id FROM household_members WHERE user_id = $1', [lan.id]);
  await query("INSERT INTO fridge_items (household_id, food_id, quantity, unit_id, location, stored_on) VALUES ($1, $2, 200, $3, 'cool', CURRENT_DATE)", [h, beef.id, beef.unitId]);
  c = await catalog();
  assert.ok(byName(c.foods, beef.name).inUse && byName(c.units, 'kg').inUse && byName(c.categories, 'Trái cây').inUse);
  for (const p of [`foods/${beef.id}`, `units/${kg.id}`, `categories/${meat.id}`]) expectError(await ad('DELETE', `/admin/${p}`), 409, 'in_use');
  ok(await ad('PUT', `/admin/foods/${beef.id}/hidden`, { hidden: true }));
  assert.equal(byName((await seen(lan)).foods, beef.name).hidden, true, 'tủ đang có nên vẫn đọc được tên, có đánh dấu ẩn');
  assert.equal(byName((await seen(homeB)).foods, beef.name), undefined, 'nhà không có món này thì không thấy nữa');
  assert.ok(await one('SELECT 1 FROM fridge_items WHERE food_id = $1', [beef.id]), 'đồ trong tủ còn nguyên');
  ok(await ad('PUT', `/admin/foods/${beef.id}/hidden`, { hidden: false }));
  assert.ok(byName((await seen(lan)).foods, beef.name));
});

test('chưa ai dùng thì xóa hẳn được', async () => {
  let c = ok(await ad('POST', '/admin/units', { name: 'vỉ', kind: 'count' }), 201);
  c = ok(await ad('DELETE', `/admin/units/${byName(c.units, 'vỉ').id}`));
  assert.equal(byName(c.units, 'vỉ'), undefined);
  c = ok(await ad('POST', '/admin/foods', { name: 'Củ đậu', categoryId: c.categories[0].id, unitId: byName(c.units, 'củ').id, conversion: { kind: 'mass', factor: 300 } }), 201);
  const onion = byName(c.foods, 'Củ đậu').id;
  c = ok(await ad('DELETE', `/admin/foods/${onion}`));
  assert.equal(byName(c.foods, 'Củ đậu'), undefined);
  assert.equal(await one('SELECT 1 FROM food_conversions WHERE food_id = $1', [onion]), null);
  expectError(await ad('DELETE', `/admin/foods/${onion}`), 404, 'not_found');
  expectError(await ad('DELETE', '/admin/foods/abc'), 404, 'not_found');
});

test('đơn vị đang dùng chỉ đổi được tên; chưa dùng thì đổi được hệ số; g và ml giữ nguyên', async () => {
  let c = await catalog();
  const kg = byName(c.units, 'kg');
  expectError(await ad('PUT', `/admin/units/${kg.id}`, { name: 'kg', kind: 'mass', factor: 900 }), 409, 'in_use');
  ok(await ad('PUT', `/admin/units/${kg.id}`, { name: 'ký', kind: 'mass', factor: 1000 }));
  ok(await ad('PUT', `/admin/units/${kg.id}`, { name: 'kg', kind: 'mass', factor: 1000 }));
  c = ok(await ad('POST', '/admin/units', { name: 'lạng', kind: 'mass', factor: 10 }), 201);
  c = ok(await ad('PUT', `/admin/units/${byName(c.units, 'lạng').id}`, { name: 'lạng', kind: 'mass', factor: 100 }));
  assert.equal(byName(c.units, 'lạng').factor, 100);
  const g = byName(c.units, 'g').id;
  for (const [m, p, b] of [['PUT', '', { name: 'gam', kind: 'mass', factor: 1 }], ['PUT', '/hidden', { hidden: true }], ['DELETE', '']]) expectError(await ad(m, `/admin/units/${g}${p}`, b), 404, 'not_found');
});

test('loại và đơn vị đang ẩn: không chọn mới được, món cũ vẫn giữ và vẫn sửa được', async () => {
  let c = await catalog();
  const fruit = byName(c.categories, 'Trái cây'), nai = byName(c.units, 'nải'), banana = byName(c.foods, 'Chuối');
  ok(await ad('PUT', `/admin/categories/${fruit.id}/hidden`, { hidden: true }));
  ok(await ad('PUT', `/admin/units/${nai.id}/hidden`, { hidden: true }));
  expectError(await ad('POST', '/admin/foods', { name: 'Xoài', categoryId: fruit.id, unitId: c.units[0].id }), 400, 'invalid', 'categoryId');
  expectError(await as(lan)('POST', '/household/foods', { name: 'Xoài', categoryId: c.categories[0].id, unitId: nai.id }), 400, 'invalid', 'unitId');
  ok(await ad('PUT', `/admin/foods/${banana.id}`, { name: 'Chuối tiêu', categoryId: fruit.id, unitId: nai.id, own: banana.own }));
  const mine = await seen(lan);
  const f = byName(mine.foods, 'Chuối tiêu');
  assert.ok(mine.units.find((u) => u.id === f.unitId)?.hidden && mine.categories.find((x) => x.id === f.categoryId)?.hidden, 'vẫn đọc được tên loại và đơn vị của món cũ');
  ok(await ad('PUT', `/admin/categories/${fruit.id}/hidden`, { hidden: false }));
  ok(await ad('PUT', `/admin/units/${nai.id}/hidden`, { hidden: false }));
});

test('BR-14: món riêng chỉ nhà mình thấy, người trong nhà dùng chung', async () => {
  const c = await seen(lan);
  const body = { name: 'Rau đay', categoryId: c.categories[0].id, unitId: byName(c.units, 'bó').id };
  const made = ok(await as(minh)('POST', '/household/foods', body), 201);
  assert.deepEqual([made.existed, made.food.isPrivate], [false, true]);
  assert.ok(byName((await seen(lan)).foods, 'Rau đay'));
  assert.equal(byName((await seen(homeB)).foods, 'Rau đay'), undefined);
  assert.equal(byName((await catalog()).foods, 'Rau đay'), undefined, 'quản trị viên cũng không thấy');
  for (const [m, p, b] of [['PUT', '', { ...body, name: 'Khác' }], ['PUT', '/hidden', { hidden: true }], ['DELETE', '']]) expectError(await ad(m, `/admin/foods/${made.food.id}${p}`, b), 404, 'not_found');
  assert.equal(ok(await as(homeB)('POST', '/household/foods', body), 201).existed, false, 'nhà khác tự thêm món cùng tên được');
});

test('BR-14: tên trùng thì dùng món đã có; thiếu loại hoặc đơn vị thì không thêm', async () => {
  const c = await seen(lan);
  const base = { categoryId: c.categories[0].id, unitId: c.units[0].id };
  const shared = ok(await as(lan)('POST', '/household/foods', { ...base, name: ' cà  CHUA ' }));
  assert.deepEqual([shared.existed, shared.food.id], [true, byName(c.foods, 'Cà chua').id]);
  const both = await Promise.all([lan, minh].map((u) => as(u)('POST', '/household/foods', { ...base, name: 'Rau ngót' })));
  assert.deepEqual(both.map((r) => r.status).sort(), [200, 201]);
  assert.equal(both[0].data.food.id, both[1].data.food.id);
  expectError(await as(lan)('POST', '/household/foods', { name: 'Kinh giới', unitId: base.unitId }), 400, 'invalid', 'categoryId');
  expectError(await as(lan)('POST', '/household/foods', { name: 'Kinh giới', categoryId: base.categoryId }), 400, 'invalid', 'unitId');
  expectError(await as(admin)('POST', '/household/foods', { ...base, name: 'Kinh giới' }), 403, 'no_household');
});

test('BR-09, BR-10: hạn gợi ý tính từ danh mục có sẵn', async () => {
  const at = async (name, place) => {
    const f = await one('SELECT * FROM foods WHERE name = $1 AND household_id IS NULL', [name]);
    return estimateExpiry(f, await one('SELECT * FROM categories WHERE id = $1', [f.category_id]), place, '2026-12-27');
  };
  assert.equal(await at('Thịt ba chỉ', 'cool'), '2026-12-30', 'theo loại');
  assert.equal(await at('Trứng gà', 'cool'), '2027-01-17', 'theo số ngày riêng');
  assert.equal(await at('Trứng gà', 'pantry'), null, 'không có số thì không đoán');
  assert.equal(await at('Muối i-ốt', 'pantry'), null);
  const salt = await one("SELECT f.needs_expiry, c.needs_expiry AS c FROM foods f JOIN categories c ON c.id = f.category_id WHERE f.name = 'Muối i-ốt'");
  assert.equal(needsExpiry(salt, { needs_expiry: salt.c }), false);
});
