import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { query } from '../src/db/index.js';
import { push } from '../src/lib/push.js';
import { notify } from '../src/services/devices.js';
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
const call = (who, method, path, body) => s.call(method, path, { token: who.token, body });
const useDevice = async (who, token) => ok(await call(who, 'POST', '/me/device', { token }));
const tokens = async () => (await query('SELECT push_token AS t FROM devices ORDER BY 1')).map((r) => r.t);
/** Máy chủ trả lời xong mới gửi thông báo, nên chờ tới khi có đủ. */
async function sent(n) {
  for (let i = 0; i < 100 && s.pushes.length < n; i++) await new Promise((r) => setTimeout(r, 10));
  await new Promise((r) => setTimeout(r, 30)); // thừa thì cũng phải lộ ra
  return s.pushes.splice(0);
}
let keys = 0;

test('giao món thì chỉ người được giao nhận, và chỉ những món mới giao', async () => {
  const lan = await s.newHousehold(), minh = await s.joinHousehold(lan);
  await useDevice(lan, 'may-lan');
  await useDevice(minh, 'may-minh');
  const foods = ok(await call(lan, 'GET', '/household/data')).catalog.foods.slice(0, 8);
  const { listId } = ok(await call(lan, 'POST', '/household/lists', { requestId: `day-tin-${++keys}`, name: 'Chợ sáng', startsOn: today(), endsOn: today() }), 201);
  const { items } = ok(await call(lan, 'POST', `/household/lists/${listId}/items`, { requestId: `day-tin-${++keys}`, items: foods.map((f) => ({ foodId: f.id, quantity: 2, unitId: f.unitId })) })).lists[0];
  const assign = async (...pairs) => ok(await call(lan, 'PUT', `/household/lists/${listId}/assign`, { items: pairs.map(([i, userId]) => ({ itemId: items[i].id, userId })) }));
  const nameOf = (i) => foods.find((f) => f.id === items[i].foodId).name;
  s.pushes.length = 0;

  await assign([0, minh.id], [1, minh.id], [2, lan.id]);
  assert.deepEqual(await sent(1), [{ tokens: ['may-minh'], title: 'Lan giao bạn mua 2 món', body: `${nameOf(0)}, ${nameOf(1)} · Chợ sáng`, data: { type: 'assigned', householdId: String((await query('SELECT household_id AS h FROM shopping_lists WHERE id = $1', [listId]))[0].h), listId: String(listId) } }]);

  await assign([0, minh.id], [1, null]); // giao lại y như cũ, và thôi giao
  assert.deepEqual(await sent(1), []);

  await assign(...[1, 2, 3, 4, 5, 6, 7].map((i) => [i, minh.id]));
  const [many] = await sent(1);
  assert.equal(many.title, 'Lan giao bạn mua 7 món');
  assert.match(many.body, / và 1 món khác · Chợ sáng$/);
});

test('lời mời vào nhà báo cho người chưa ở nhà nào', async () => {
  const lan = await s.newHousehold('Nhà Lan'), hoa = await s.newUser('Hoa'), other = await s.newHousehold('Nhà khác');
  await useDevice(hoa, 'may-hoa');
  await useDevice(other, 'may-khac');
  for (const email of [hoa.email, other.email, 'chua-co@example.com']) ok(await call(lan, 'POST', '/household/invites', { email }), 201);
  assert.deepEqual(await sent(1), [{ tokens: ['may-hoa'], title: 'Lan mời bạn vào gia đình', body: 'Mở app để vào Nhà Lan.', data: { type: 'invite' } }]);
});

test('mã thiết bị đi theo phiên: đổi mã, đổi người, đăng xuất, khóa tài khoản', async () => {
  await query('DELETE FROM devices');
  const a = await s.newUser('An'), b = await s.newUser('Bình');
  assert.equal((await s.call('POST', '/me/device', { body: { token: 'x' } })).status, 401);
  assert.equal((await call(a, 'POST', '/me/device', {})).status, 400);
  await useDevice(a, 'ma-cu');
  await useDevice(a, 'ma-moi');
  await useDevice(a, 'ma-moi');
  assert.deepEqual(await tokens(), ['ma-moi']);
  await useDevice(b, 'ma-moi'); // cùng điện thoại, Bình đăng nhập
  await notify(a.id, { title: 'Cho An' });
  await notify(b.id, { title: 'Cho Bình' });
  assert.deepEqual((await sent(1)).map((p) => p.title), ['Cho Bình']);
  await query('UPDATE users SET locked_at = now() WHERE id = $1', [b.id]);
  await notify(b.id, { title: 'Đã khóa' });
  assert.deepEqual(await sent(0), []);
  await query('UPDATE users SET locked_at = NULL WHERE id = $1', [b.id]);
  ok(await call(b, 'POST', '/auth/logout'));
  assert.deepEqual(await tokens(), []);
});

test('mã đã chết thì bỏ; Firebase lỗi thì giữ mã và không ném lỗi', async (t) => {
  await query('DELETE FROM devices');
  const a = await s.newUser('An'), again = ok(await s.call('POST', '/auth/login', { body: { email: a.email, password: 'matkhau123' } }));
  await useDevice(a, 'con-song');
  await useDevice(again, 'da-chet');
  const real = push.deliver;
  t.after(() => { push.deliver = real; });
  t.mock.method(console, 'error', () => {});
  push.deliver = async () => { throw new Error('mất mạng'); };
  await notify(a.id, { title: 'x' });
  assert.deepEqual(await tokens(), ['con-song', 'da-chet']);
  push.deliver = async () => ['da-chet'];
  await notify(a.id, { title: 'x' });
  assert.deepEqual(await tokens(), ['con-song']);
});
