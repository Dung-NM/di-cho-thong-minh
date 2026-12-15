import pg from 'pg';
import { closeDb, openDb } from '../src/db/index.js';
import { createApp } from '../src/app.js';
import { config } from '../src/config.js';
import { mailer } from '../src/lib/mailer.js';
import { push } from '../src/lib/push.js';
import { resetLimits } from '../src/services/accounts.js';

/** Có TEST_DATABASE_URL thì kiểm trên PostgreSQL thật, mỗi tệp một cơ sở dữ liệu mới tạo rồi xóa; không bao giờ đụng cơ sở dữ liệu ghi trong địa chỉ. */
async function newDatabase() {
  const server = process.env.TEST_DATABASE_URL;
  if (!server) return { databaseUrl: '', drop: async () => {} };
  const name = `kiem_thu_${process.pid}_${Date.now()}`, url = new URL(server);
  const run = async (sql) => {
    const client = new pg.Client({ connectionString: server });
    await client.connect();
    await client.query(sql).finally(() => client.end());
  };
  await run(`CREATE DATABASE ${name}`);
  url.pathname = `/${name}`;
  return { databaseUrl: url.href, drop: () => run(`DROP DATABASE ${name} WITH (FORCE)`) };
}

/** Máy chủ thật với cơ sở dữ liệu trong bộ nhớ; thư và thông báo đẩy được giữ lại trong `mails`, `pushes`. */
export async function startServer() {
  const { databaseUrl, drop } = await newDatabase();
  await openDb({ databaseUrl, dataDir: 'memory://' });
  Object.assign(config.ai, { on: false, provider: 'claude', geminiKey: '' }); // máy đang có khóa thật thì kiểm thử cũng không được gọi AI
  delete process.env.AI_MODEL;
  const mails = [];
  mailer.send = async (m) => void mails.push(m);
  const pushes = [];
  push.deliver = async (tokens, message) => (pushes.push({ tokens, ...message }), []);
  const server = createApp().listen(0, '127.0.0.1');
  await new Promise((r) => server.once('listening', r));
  const base = `http://127.0.0.1:${server.address().port}`;

  /** Trả về { status, data, error }. */
  const call = async (method, path, { token, body } = {}) => {
    const res = await fetch(base + path, {
      method,
      headers: { ...(token && { authorization: `Bearer ${token}` }), ...(body !== undefined && { 'content-type': 'application/json' }) },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    return { status: res.status, ...(await res.json()) };
  };
  const lastCode = (to, purpose = 'verify') => mails.findLast((m) => m.to === to && m.purpose === purpose)?.code;

  let n = 0;
  /** Đăng ký và xác minh xong một người mới. */
  const newUser = async (name = 'Lan') => {
    const email = `u${++n}@example.com`;
    resetLimits();
    await call('POST', '/auth/register', { body: { name, email, password: 'matkhau123' } });
    const { data } = await call('POST', '/auth/verify', { body: { email, password: 'matkhau123', code: lastCode(email) } });
    const { data: snap } = await call('GET', '/me', { token: data.token });
    return { email, token: data.token, id: snap.me.id };
  };
  const newHousehold = async (name = 'Nhà mình') => {
    const owner = await newUser('Lan');
    await call('POST', '/household', { token: owner.token, body: { name } });
    return owner;
  };
  /** Mời rồi chấp nhận, trả về thành viên mới. */
  const joinHousehold = async (owner, name = 'Minh') => {
    const user = await newUser(name);
    await call('POST', '/household/invites', { token: owner.token, body: { email: user.email } });
    const { data } = await call('GET', '/me', { token: user.token });
    await call('POST', `/invites/${data.invites[0].id}/accept`, { token: user.token });
    return user;
  };
  const stop = async () => {
    server.close();
    server.closeAllConnections();
    await closeDb();
    await drop();
  };
  return { base, call, mails, pushes, lastCode, newUser, newHousehold, joinHousehold, stop };
}
