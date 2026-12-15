import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { config } from '../src/config.js';
import { startServer } from './support.js';

let s;
before(async () => {
  config.behindProxy = true;
  s = await startServer();
});
after(() => s.stop());

const login = async (email, headers) => (await fetch(`${s.base}/auth/login`, { method: 'POST', headers: { 'content-type': 'application/json', ...headers }, body: JSON.stringify({ email, password: 'sai-mat-khau' }) })).status;

test('sau proxy: mỗi người một giới hạn riêng, đổi X-Forwarded-For không lách được', async () => {
  const from = (ip, fake) => ({ 'cf-connecting-ip': ip, 'x-forwarded-for': `${fake}, 172.70.0.1` });
  for (let i = 0; i < 5; i++) assert.equal(await login('lan@example.com', from('1.1.1.1', `9.9.9.${i}`)), 401);
  assert.equal(await login('lan@example.com', from('1.1.1.1', '9.9.9.99')), 429);
  assert.equal(await login('lan@example.com', from('2.2.2.2', '9.9.9.99')), 401);
});

test('kiểm tra còn sống không đụng cơ sở dữ liệu', async () => {
  assert.deepEqual(await (await fetch(`${s.base}/alive`)).json(), { data: { status: 'ok' } });
});
