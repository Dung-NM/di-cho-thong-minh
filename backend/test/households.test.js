import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { one } from '../src/db/index.js';
import { startServer } from './support.js';

let s;
const expectError = (r, status, code) => {
  assert.equal(r.status, status, JSON.stringify(r));
  assert.equal(r.error.code, code);
};
const me = async (u) => (await s.call('GET', '/me', { token: u.token })).data;
const invite = (owner, email) => s.call('POST', '/household/invites', { token: owner.token, body: { email } });

before(async () => { s = await startServer(); });
after(() => s.stop());

test('tạo gia đình: người tạo là chủ hộ', async () => {
  const u = await s.newUser('Lan');
  expectError(await s.call('POST', '/household', { token: u.token, body: { name: '  ' } }), 400, 'invalid');
  const r = await s.call('POST', '/household', { token: u.token, body: { name: 'Nhà mình' } });
  assert.equal(r.status, 201);
  const h = r.data.household;
  assert.deepEqual({ ...h, id: 0 }, { id: 0, name: 'Nhà mình', isOwner: true, warnDays: 3, members: [{ id: u.id, name: 'Lan', email: u.email, isOwner: true }], pending: [] });
});

test('BR-06: bấm tạo hai lần liền chỉ ra một gia đình', async () => {
  const u = await s.newUser();
  const go = () => s.call('POST', '/household', { token: u.token, body: { name: 'Nhà đôi' } });
  const both = await Promise.all([go(), go()]);
  assert.deepEqual(both.map((r) => r.status).sort(), [201, 409]);
  assert.equal((await one("SELECT count(*) AS n FROM households WHERE name = 'Nhà đôi'")).n, 1);
});

test('mời, chấp nhận: hai bên cùng thấy nhau', async () => {
  const owner = await s.newHousehold('Nhà A');
  const minh = await s.newUser('Minh');
  assert.deepEqual((await invite(owner, minh.email.toUpperCase())).data.household.pending.map((p) => p.email), [minh.email]);
  const seen = (await me(minh)).invites;
  assert.deepEqual(seen, [{ id: seen[0].id, householdName: 'Nhà A', invitedBy: 'Lan' }]);
  const r = await s.call('POST', `/invites/${seen[0].id}/accept`, { token: minh.token });
  assert.equal(r.data.household.name, 'Nhà A');
  assert.equal(r.data.household.isOwner, false);
  const h = (await me(owner)).household;
  assert.deepEqual(h.members.map((m) => [m.name, m.isOwner]), [['Lan', true], ['Minh', false]]);
  assert.deepEqual(h.pending, []);
});

test('mời email chưa có tài khoản: đăng ký xong là thấy lời mời', async () => {
  const owner = await s.newHousehold('Nhà chờ');
  const next = `u${Number(/\d+/.exec(owner.email)[0]) + 1}@example.com`;
  assert.equal((await invite(owner, next)).status, 201);
  const u = await s.newUser('Hoa');
  assert.equal(u.email, next);
  assert.equal((await me(u)).invites[0].householdName, 'Nhà chờ');
});

test('từ chối, hủy: lời mời biến mất và không nhận lại được', async () => {
  const owner = await s.newHousehold();
  const u = await s.newUser();
  await invite(owner, u.email);
  const [a] = (await me(u)).invites;
  assert.deepEqual((await s.call('POST', `/invites/${a.id}/decline`, { token: u.token })).data.invites, []);
  expectError(await s.call('POST', `/invites/${a.id}/accept`, { token: u.token }), 404, 'invite_gone');
  await invite(owner, u.email); // từ chối rồi vẫn mời lại được
  const [b] = (await me(u)).invites;
  assert.equal((await s.call('DELETE', `/household/invites/${b.id}`, { token: owner.token })).status, 200);
  expectError(await s.call('POST', `/invites/${b.id}/accept`, { token: u.token }), 404, 'invite_gone');
  assert.equal((await me(u)).household, null);
});

test('một lời mời được chấp nhận hai lần cùng lúc: chỉ vào một lần', async () => {
  const owner = await s.newHousehold();
  const u = await s.newUser();
  await invite(owner, u.email);
  const [i] = (await me(u)).invites;
  const both = await Promise.all([1, 2].map(() => s.call('POST', `/invites/${i.id}/accept`, { token: u.token })));
  assert.deepEqual(both.map((r) => r.status).sort(), [200, 404]);
  assert.equal((await me(owner)).household.members.length, 2);
});

test('BR-06: đang ở một nhà thì không vào thêm nhà khác, lời mời vẫn còn nguyên', async () => {
  const a = await s.newHousehold('A');
  const b = await s.newHousehold('B');
  const u = await s.newUser();
  await invite(a, u.email);
  await invite(b, u.email);
  const list = (await me(u)).invites;
  assert.equal(list.length, 2);
  const both = await Promise.all(list.map((i) => s.call('POST', `/invites/${i.id}/accept`, { token: u.token })));
  assert.deepEqual(both.map((r) => r.status).sort(), [200, 409]);
  assert.equal((await one("SELECT count(*) AS n FROM household_invites WHERE email = $1 AND status = 'pending'", [u.email])).n, 1);
});

test('người lạ không nhận được lời mời của người khác', async () => {
  const owner = await s.newHousehold();
  const u = await s.newUser();
  const thief = await s.newUser('Lạ');
  await invite(owner, u.email);
  const [i] = (await me(u)).invites;
  for (const act of ['accept', 'decline']) expectError(await s.call('POST', `/invites/${i.id}/${act}`, { token: thief.token }), 404, 'invite_gone');
  assert.equal((await me(u)).invites.length, 1);
});

test('mời trùng, mời người đã ở trong nhà, mời sai email', async () => {
  const owner = await s.newHousehold();
  const minh = await s.joinHousehold(owner);
  expectError(await invite(owner, minh.email), 409, 'already_member');
  expectError(await invite(owner, owner.email), 409, 'already_member');
  await invite(owner, 'x@example.com');
  expectError(await invite(owner, 'X@example.com'), 409, 'already_invited');
  expectError(await invite(owner, 'x@'), 400, 'invalid');
});

test('thành viên thường không mời, không hủy, không xóa được ai', async () => {
  const owner = await s.newHousehold();
  const minh = await s.joinHousehold(owner, 'Minh');
  const hoa = await s.joinHousehold(owner, 'Hoa');
  const p = (await invite(owner, 'cho@example.com')).data.household.pending[0];
  expectError(await invite(minh, 'y@example.com'), 403, 'not_owner');
  expectError(await s.call('DELETE', `/household/invites/${p.id}`, { token: minh.token }), 403, 'not_owner');
  for (const who of [hoa, owner, minh]) expectError(await s.call('DELETE', `/household/members/${who.id}`, { token: minh.token }), 403, 'not_owner');
  assert.equal((await me(owner)).household.members.length, 3);
});

test('NFR-02: chủ nhà A không đụng được vào thành viên và lời mời của nhà B', async () => {
  const a = await s.newHousehold('A');
  const b = await s.newHousehold('B');
  const minh = await s.joinHousehold(b);
  const p = (await invite(b, 'choB@example.com')).data.household.pending[0];
  expectError(await s.call('DELETE', `/household/members/${minh.id}`, { token: a.token }), 404, 'not_found');
  expectError(await s.call('DELETE', `/household/invites/${p.id}`, { token: a.token }), 404, 'invite_gone');
  const h = (await me(b)).household;
  assert.deepEqual([h.members.length, h.pending.length], [2, 1]);
});

test('xóa thành viên: người đó mất quyền ngay, sau đó vào nhà khác được', async () => {
  const owner = await s.newHousehold();
  const minh = await s.joinHousehold(owner);
  expectError(await s.call('DELETE', `/household/members/${owner.id}`, { token: owner.token }), 409, 'is_owner');
  assert.equal((await s.call('DELETE', `/household/members/${minh.id}`, { token: owner.token })).data.household.members.length, 1);
  assert.equal((await me(minh)).household, null);
  expectError(await invite(minh, 'z@example.com'), 403, 'no_household');
  expectError(await s.call('DELETE', `/household/members/${minh.id}`, { token: owner.token }), 404, 'not_found');
  assert.equal((await s.call('POST', '/household', { token: minh.token, body: { name: 'Nhà mới' } })).status, 201);
});

test('chưa đăng nhập thì mọi đường dẫn đều bị chặn, id vớ vẩn không làm sập', async () => {
  for (const [m, p] of [['GET', '/me'], ['POST', '/household'], ['POST', '/household/invites'], ['DELETE', '/household/members/1'], ['POST', '/invites/1/accept']]) {
    expectError(await s.call(m, p, m === 'POST' ? { body: {} } : {}), 401, 'signed_out');
  }
  const owner = await s.newHousehold();
  for (const bad of ['abc', '-1', '1.5', '99999999999999999999']) expectError(await s.call('DELETE', `/household/members/${bad}`, { token: owner.token }), 404, 'not_found');
  expectError(await s.call('GET', '/khong-co', { token: owner.token }), 404, 'not_found');
});
