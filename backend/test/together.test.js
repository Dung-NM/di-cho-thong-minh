import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { changed, waitForChange, waitingCount } from '../src/services/changes.js';
import { query } from '../src/db/index.js';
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
const refused = (r, status, code) => assert.deepEqual([r.status, r.error?.code], [status, code], JSON.stringify(r));
let keys = 0;
const key = () => `cung-nhau-${++keys}`;

/** Lan là chủ hộ, Minh là thành viên, một danh sách có ba món. */
async function home() {
  const lan = await s.newHousehold(), minh = await s.joinHousehold(lan);
  const call = (who, method, path, body) => s.call(method, path, { token: who.token, body });
  const { catalog } = ok(await call(lan, 'GET', '/household/data'));
  const foods = catalog.foods.slice(0, 3);
  const { listId } = ok(await call(lan, 'POST', '/household/lists', { requestId: key(), name: 'Chợ', startsOn: today(), endsOn: today() }), 201);
  const data = ok(await call(lan, 'POST', `/household/lists/${listId}/items`, { requestId: key(), items: foods.map((f) => ({ foodId: f.id, quantity: 2, unitId: f.unitId })) }));
  return { lan, minh, call, listId, catalog, foods, items: data.lists[0].items, data };
}

test('chờ thay đổi: có là báo ngay, hết giờ thì trả số cũ, đóng kết nối thì thôi chờ', async () => {
  const id = -1, { rev } = await waitForChange(id, null, 1000);
  const waiting = [waitForChange(id, rev, 5000), waitForChange(id, rev, 5000)];
  assert.equal(waitingCount(id), 2);
  changed(-2); // nhà khác
  assert.equal(waitingCount(id), 2);
  changed(id);
  const [a, b] = await Promise.all(waiting);
  assert.ok(a.rev !== rev && a.rev === b.rev);
  assert.deepEqual(await waitForChange(id, a.rev, 20), a);
  const stop = new AbortController(), last = waitForChange(id, a.rev, 60_000, stop.signal);
  stop.abort();
  await last;
  assert.equal(waitingCount(id), 0);
});

test('người này đổi thì máy người kia biết ngay; xem, hỏi hay bị từ chối thì không tính là đổi', async () => {
  const { lan, minh, call, listId, items } = await home(), other = await s.newHousehold('Nhà khác');
  const rev = async (who = minh) => ok(await call(who, 'GET', '/household/data')).rev;
  const wait = (since, who = minh) => call(who, 'GET', `/household/changes?since=${since}`);
  let now = await rev();
  const outside = await rev(other);

  const waiting = wait(now);
  await new Promise((r) => setTimeout(r, 50));
  const mine = ok(await call(lan, 'PUT', `/household/lists/${listId}/status`, { status: 'shopping' })).rev;
  assert.equal(ok(await waiting).rev, mine, 'máy vừa đổi nhận đúng số mới nhất');
  now = await rev();
  assert.equal(now, mine);

  const mark = { requestId: key(), key: key(), action: 'buy', itemId: items[0].id, quantity: 2, price: null, location: 'cool', day: today(), expiresOn: null, estimated: false };
  const marked = ok(await call(minh, 'POST', '/household/marks', { marks: [mark] }));
  assert.notEqual(marked.rev, now);
  assert.equal(marked.lists[0].items[0].bought.by, minh.id);
  now = marked.rev;

  ok(await call(lan, 'POST', '/household/ideas', { wish: '', servings: 2 }));
  ok(await call(lan, 'POST', '/household/plan/needs', { startsOn: today(), endsOn: today() }));
  refused(await call(lan, 'PUT', `/household/lists/${listId}/status`, { status: 'x' }), 400, 'invalid');
  assert.equal(await rev(), now);

  ok(await call(lan, 'PUT', '/household/warn-days', { warnDays: 5 })); // không trả về dữ liệu của tủ nhưng vẫn là đổi
  assert.notEqual(await rev(), now);
  assert.equal(await rev(other), outside);

  await query("UPDATE users SET system_role = 'admin' WHERE id = $1", [lan.id]);
  ok(await call(lan, 'POST', '/admin/units', { name: 'túi', kind: 'count' }), 201);
  await new Promise((r) => setTimeout(r, 20));
  assert.notEqual(await rev(other), outside, 'danh mục chung đổi thì nhà nào cũng biết');
});

test('người bị xóa khỏi nhà đang chờ thì được báo, hỏi tiếp thì không vào được', async () => {
  const { lan, minh, call } = await home();
  const waiting = call(minh, 'GET', `/household/changes?since=${ok(await call(minh, 'GET', '/household/data')).rev}`);
  await new Promise((r) => setTimeout(r, 50));
  ok(await call(lan, 'DELETE', `/household/members/${minh.id}`));
  ok(await waiting);
  refused(await call(minh, 'GET', '/household/data'), 403, 'no_household');
});

test('chủ hộ giao món; thành viên không giao được; xóa người thì món của họ thành chưa giao', async () => {
  const { lan, minh, call, listId, items, data } = await home(), stranger = await s.newUser('Lạ');
  assert.deepEqual(data.me, { id: lan.id, isOwner: true });
  const path = `/household/lists/${listId}/assign`, line = (i, userId) => ({ itemId: items[i].id, userId });
  refused(await call(minh, 'PUT', path, { items: [line(0, minh.id)] }), 403, 'not_owner');
  refused(await call(lan, 'PUT', path, { items: [line(0, stranger.id)] }), 409, 'member_gone');
  refused(await call(lan, 'PUT', path, { items: [] }), 400, 'invalid');
  const who = (d) => d.lists.find((l) => l.id === listId).items.map((i) => i.assignedTo);
  assert.deepEqual(who(ok(await call(lan, 'PUT', path, { items: [line(0, minh.id), line(1, minh.id), line(2, lan.id)] }))), [minh.id, minh.id, lan.id]);
  assert.deepEqual(who(ok(await call(lan, 'PUT', path, { items: [line(1, null), { itemId: 999_999, userId: lan.id }] }))), [minh.id, null, lan.id]);
  ok(await call(lan, 'DELETE', `/household/members/${minh.id}`));
  assert.deepEqual(who(ok(await call(lan, 'GET', '/household/data'))), [null, null, lan.id]);
  ok(await call(lan, 'PUT', `/household/lists/${listId}/status`, { status: 'cancelled' }));
  refused(await call(lan, 'PUT', path, { items: [line(0, lan.id)] }), 409, 'list_closed');
});

test('cách bảo quản: loại nào cũng có, quản trị viên sửa và bỏ trống được', async () => {
  const { lan, call, catalog } = await home();
  assert.ok(catalog.categories.every((c) => c.tip.length > 20 && c.tip.length <= 300));
  assert.ok(catalog.foods.filter((f) => f.tip).length >= 20);
  await query("UPDATE users SET system_role = 'admin' WHERE id = $1", [lan.id]);
  const f = catalog.foods.find((x) => x.name === 'Khoai tây'), c = catalog.categories[0];
  const body = { name: f.name, categoryId: f.categoryId, unitId: f.unitId, own: f.own, conversion: null };
  const tip = async (more) => ok(await call(lan, 'PUT', `/admin/foods/${f.id}`, { ...body, ...more })).foods.find((x) => x.id === f.id).tip;
  assert.equal(await tip({ tip: '  Để nơi tối.  ' }), 'Để nơi tối.');
  assert.equal(await tip({ tip: ' ' }), null);
  refused(await call(lan, 'PUT', `/admin/foods/${f.id}`, { ...body, tip: 'a'.repeat(301) }), 400, 'invalid');
  assert.equal(ok(await call(lan, 'PUT', `/admin/categories/${c.id}`, { name: c.name, needsExpiry: c.needsExpiry, days: c.days, tip: 'Mới' })).categories.find((x) => x.id === c.id).tip, 'Mới');
});
