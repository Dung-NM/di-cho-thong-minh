import { after, before, beforeEach, mock, test } from 'node:test';
import assert from 'node:assert/strict';
import { one, query } from '../src/db/index.js';
import { resetLimits } from '../src/services/accounts.js';
import { startServer } from './support.js';

let s;
const MINUTE = 60_000;
const post = (path, body, token) => s.call('POST', path, { body, token });
const expectError = (r, status, code, field) => {
  assert.equal(r.status, status, JSON.stringify(r));
  assert.equal(r.error.code, code);
  if (field) assert.equal(r.error.field, field);
};
/** Tua đồng hồ của máy chủ đi `ms` trong lúc chạy fn. */
const later = async (ms, fn) => {
  mock.timers.enable({ apis: ['Date'], now: Date.now() + ms });
  try {
    return await fn();
  } finally {
    mock.timers.reset();
  }
};
const wrong = (code) => String((Number(code) + 1) % 1_000_000).padStart(6, '0');

before(async () => { s = await startServer(); });
after(() => s.stop());
beforeEach(() => resetLimits());

test('đăng ký, xác minh, đăng nhập, đăng xuất', async () => {
  const email = 'lan@example.com';
  const r = await post('/auth/register', { name: '  Lan  Anh ', email: ' LAN@Example.com ', password: 'matkhau123' });
  assert.equal(r.status, 201);
  assert.equal(r.data.email, email);
  assert.ok(r.data.resendIn > 50 && r.data.resendIn <= 60);
  assert.match(s.lastCode(email), /^\d{6}$/);

  const v = await post('/auth/verify', { email, password: 'matkhau123', code: s.lastCode(email) });
  assert.equal(v.status, 200);
  const me = await s.call('GET', '/me', { token: v.data.token });
  assert.deepEqual(me.data, { me: { id: me.data.me.id, name: 'Lan Anh', email, isAdmin: false }, household: null, invites: [] });

  const l = await post('/auth/login', { email: 'Lan@example.com', password: 'matkhau123' });
  assert.notEqual(l.data.token, v.data.token);
  assert.equal((await post('/auth/logout', undefined, l.data.token)).status, 200);
  expectError(await s.call('GET', '/me', { token: l.data.token }), 401, 'signed_out');
  assert.equal((await s.call('GET', '/me', { token: v.data.token })).status, 200, 'máy khác không bị thoát');
});

test('mật khẩu, mã và token không nằm nguyên văn trong cơ sở dữ liệu (NFR-01)', async () => {
  const u = await s.newUser();
  await post('/auth/resend', { email: u.email, purpose: 'reset' });
  const dump = JSON.stringify([await query('SELECT * FROM users'), await query('SELECT * FROM sessions'), await query('SELECT code_hash FROM email_codes')]);
  for (const secret of ['matkhau123', u.token, s.lastCode(u.email, 'reset')]) assert.ok(!dump.includes(secret));
});

test('ô nhập sai được báo đúng ô', async () => {
  const ok = { name: 'Lan', email: 'a@b.com', password: 'matkhau123' };
  for (const [change, field] of [
    [{ name: '   ' }, 'name'], [{ name: 'x'.repeat(51) }, 'name'], [{ email: 'minh@example' }, 'email'], [{ email: 'a b@c.com' }, 'email'],
    [{ email: { $ne: 1 } }, 'email'], [{ password: '1234567' }, 'password'], [{ password: 12345678 }, 'password'],
  ]) expectError(await post('/auth/register', { ...ok, ...change }), 400, 'invalid', field);
  expectError(await post('/auth/register', undefined), 400, 'invalid', 'name');
  expectError(await post('/auth/verify', { email: 'a@b.com', password: 'x', code: '12a456' }), 400, 'invalid', 'code');
});

test('sai mật khẩu và email không tồn tại trả lời giống hệt nhau', async () => {
  const u = await s.newUser();
  const a = await post('/auth/login', { email: u.email, password: 'saimatkhau' });
  const b = await post('/auth/login', { email: 'khongco@example.com', password: 'saimatkhau' });
  expectError(a, 401, 'bad_login', 'password');
  assert.deepEqual(a, b);
});

test('gõ dấu tiếng Việt kiểu tổ hợp hay dựng sẵn đều đăng nhập được', async () => {
  const email = 'dau@example.com';
  await post('/auth/register', { name: 'Dấu', email, password: 'mậtkhẩuđẹp'.normalize('NFD') });
  assert.equal((await post('/auth/verify', { email, password: 'mậtkhẩuđẹp'.normalize('NFC'), code: s.lastCode(email) })).status, 200);
});

test('thử sai 5 lần thì phải đợi, kể cả gửi dồn cùng lúc; hết 15 phút thì vào được', async () => {
  const u = await s.newUser();
  const tries = await Promise.all(Array.from({ length: 12 }, () => post('/auth/login', { email: u.email, password: 'saimatkhau' })));
  assert.equal(tries.filter((r) => r.status === 401).length, 5);
  assert.equal(tries.filter((r) => r.status === 429).length, 7);
  expectError(await post('/auth/login', { email: u.email, password: 'matkhau123' }), 429, 'too_many');
  await later(15 * MINUTE + 1000, async () => assert.equal((await post('/auth/login', { email: u.email, password: 'matkhau123' })).status, 200));
});

test('chưa xác minh thì không đăng nhập được; chỉ báo điều đó khi mật khẩu đúng', async () => {
  const email = 'chua@example.com';
  await post('/auth/register', { name: 'A', email, password: 'matkhau123' });
  expectError(await post('/auth/login', { email, password: 'saimatkhau' }), 401, 'bad_login');
  expectError(await post('/auth/login', { email, password: 'matkhau123' }), 403, 'unverified');
});

test('mã sai 5 lần thì mã đúng cũng hết dùng được, kể cả gửi dồn', async () => {
  const email = 'sai5@example.com';
  await post('/auth/register', { name: 'A', email, password: 'matkhau123' });
  const code = s.lastCode(email);
  await Promise.all(Array.from({ length: 8 }, () => post('/auth/verify', { email, password: 'matkhau123', code: wrong(code) })));
  expectError(await post('/auth/verify', { email, password: 'matkhau123', code }), 400, 'bad_code', 'code');
  await later(MINUTE + 1000, async () => {
    assert.equal((await post('/auth/resend', { email })).status, 200);
    assert.equal((await post('/auth/verify', { email, password: 'matkhau123', code: s.lastCode(email) })).status, 200, 'mã mới dùng được');
  });
});

test('mã dùng được trong 15 phút, quá là hết hạn', async () => {
  for (const [name, wait, status] of [['con', 14, 200], ['het', 15.1, 400]]) {
    const email = `${name}@example.com`;
    await post('/auth/register', { name: 'A', email, password: 'matkhau123' });
    await later(wait * MINUTE, async () => assert.equal((await post('/auth/verify', { email, password: 'matkhau123', code: s.lastCode(email) })).status, status));
  }
});

test('một mã chỉ dùng được một lần, kể cả gửi hai yêu cầu cùng lúc', async () => {
  const u = await s.newUser();
  await post('/auth/resend', { email: u.email, purpose: 'reset' });
  const body = { email: u.email, code: s.lastCode(u.email, 'reset'), password: 'matkhaumoi' };
  const both = await Promise.all([post('/auth/reset', body), post('/auth/reset', body)]);
  assert.deepEqual(both.map((r) => r.status).sort(), [200, 400]);
  expectError(await post('/auth/reset', body), 400, 'bad_code');
});

test('gửi lại mã phải cách 60 giây, tối đa 5 lần mỗi giờ; mã cũ hết dùng được', async () => {
  const email = 'guilai@example.com';
  await post('/auth/register', { name: 'A', email, password: 'matkhau123' });
  const first = s.lastCode(email);
  expectError(await post('/auth/resend', { email }), 429, 'too_many');
  for (let i = 1; i <= 4; i++) await later(i * 61_000, async () => assert.equal((await post('/auth/resend', { email })).status, 200));
  await later(5 * 61_000, async () => {
    const r = await post('/auth/resend', { email });
    expectError(r, 429, 'too_many');
    assert.match(r.error.message, /phút/);
    if (first !== s.lastCode(email)) expectError(await post('/auth/verify', { email, password: 'matkhau123', code: first }), 400, 'bad_code');
  });
});

test('quên mật khẩu không để lộ email nào có tài khoản', async () => {
  const u = await s.newUser();
  const sent = s.mails.length;
  const real = await post('/auth/resend', { email: u.email, purpose: 'reset' });
  const fake = await post('/auth/resend', { email: 'ma@example.com', purpose: 'reset' });
  assert.equal(real.status, fake.status);
  assert.deepEqual(Object.keys(real.data), Object.keys(fake.data));
  assert.equal(s.mails.length, sent + 1, 'chỉ gửi cho email có thật');
  assert.deepEqual((await post('/auth/resend', { email: u.email, purpose: 'reset' })).status, (await post('/auth/resend', { email: 'ma@example.com', purpose: 'reset' })).status);
  const a = await post('/auth/reset', { email: u.email, code: wrong(s.lastCode(u.email, 'reset')), password: 'matkhaumoi' });
  const b = await post('/auth/reset', { email: 'ma@example.com', code: '123456', password: 'matkhaumoi' });
  assert.deepEqual(a, b);
});

test('đặt lại mật khẩu: mật khẩu cũ hết dùng được, mọi máy bị thoát', async () => {
  const u = await s.newUser();
  const other = (await post('/auth/login', { email: u.email, password: 'matkhau123' })).data.token;
  await post('/auth/resend', { email: u.email, purpose: 'reset' });
  assert.equal((await post('/auth/reset', { email: u.email, code: s.lastCode(u.email, 'reset'), password: 'matkhaumoi' })).status, 200);
  for (const token of [u.token, other]) expectError(await s.call('GET', '/me', { token }), 401, 'signed_out');
  expectError(await post('/auth/login', { email: u.email, password: 'matkhau123' }), 401, 'bad_login');
  assert.equal((await post('/auth/login', { email: u.email, password: 'matkhaumoi' })).status, 200);
});

test('mã xác minh không dùng để đặt lại mật khẩu được', async () => {
  const email = 'nham@example.com';
  await post('/auth/register', { name: 'A', email, password: 'matkhau123' });
  expectError(await post('/auth/reset', { email, code: s.lastCode(email), password: 'matkhaumoi' }), 400, 'bad_code');
});

test('email đã xác minh không đăng ký đè được', async () => {
  const u = await s.newUser();
  expectError(await post('/auth/register', { name: 'Kẻ gian', email: u.email, password: 'matkhaukhac' }), 409, 'email_taken', 'email');
  assert.equal((await post('/auth/login', { email: u.email, password: 'matkhau123' })).status, 200);
});

test('người khác đăng ký đè lúc chưa xác minh: mã của mình không kích hoạt mật khẩu của họ', async () => {
  const email = 'de@example.com';
  await post('/auth/register', { name: 'Mình', email, password: 'matkhau123' });
  await post('/auth/register', { name: 'Kẻ gian', email, password: 'matkhaugian' });
  expectError(await post('/auth/verify', { email, password: 'matkhau123', code: s.lastCode(email) }), 400, 'bad_code');
  expectError(await post('/auth/login', { email, password: 'matkhaugian' }), 403, 'unverified');
});

test('hai lần đăng ký cùng email cùng lúc chỉ tạo một tài khoản', async () => {
  const body = { name: 'A', email: 'doi@example.com', password: 'matkhau123' };
  const both = await Promise.all([post('/auth/register', body), post('/auth/register', body)]);
  assert.deepEqual(both.map((r) => r.status), [201, 201]);
  assert.equal((await one("SELECT count(*) AS n FROM users WHERE email = 'doi@example.com'")).n, 1);
});

test('tài khoản bị khóa: phiên đang mở mất ngay, không đăng nhập và không đặt lại mật khẩu được', async () => {
  const u = await s.newUser();
  await query('UPDATE users SET locked_at = now() WHERE id = $1', [u.id]);
  expectError(await s.call('GET', '/me', { token: u.token }), 401, 'signed_out');
  expectError(await post('/auth/login', { email: u.email, password: 'matkhau123' }), 403, 'locked');
  expectError(await post('/auth/login', { email: u.email, password: 'saimatkhau' }), 401, 'bad_login');
  const sent = s.mails.length;
  await post('/auth/resend', { email: u.email, purpose: 'reset' });
  assert.equal(s.mails.length, sent);
});

test('phiên hết hạn sau 90 ngày; token lạ hoặc viết sai kiểu bị từ chối', async () => {
  const u = await s.newUser();
  await later(89 * 24 * 60 * MINUTE, async () => assert.equal((await s.call('GET', '/me', { token: u.token })).status, 200));
  await later(91 * 24 * 60 * MINUTE, async () => expectError(await s.call('GET', '/me', { token: u.token }), 401, 'signed_out'));
  expectError(await s.call('GET', '/me', { token: 'abc' }), 401, 'signed_out');
  expectError(await s.call('GET', '/me'), 401, 'signed_out');
});
