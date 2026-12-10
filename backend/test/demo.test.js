import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { after, before, test } from 'node:test';
import { ACCOUNTS, PASSWORD, seedDemo } from '../scripts/demo_data.js';
import { createApp } from '../src/app.js';
import { mailer } from '../src/lib/mailer.js';
import { today } from '../src/rules/expiry.js';
import { startServer } from './support.js';

let s;
before(async () => (s = await startServer()));
after(() => s.stop());

test('dữ liệu mẫu: hai người chung nhà, có đồ sắp hết hạn, danh sách đang mua và bữa hôm nay', async () => {
  const send = mailer.send;
  await seedDemo(s.base);
  assert.equal(mailer.send, send, 'trả lại nơi gửi mã như cũ');

  const views = [];
  for (const { email } of ACCOUNTS) {
    const { data } = await s.call('POST', '/auth/login', { body: { email, password: PASSWORD } });
    const me = (await s.call('GET', '/me', { token: data.token })).data;
    views.push({ me, home: (await s.call('GET', '/household/data', { token: data.token })).data, stats: (await s.call('GET', '/household/stats?by=month', { token: data.token })).data });
  }
  const [lan, minh] = views;
  assert.equal(lan.me.me.isAdmin, true);
  assert.equal(minh.me.me.isAdmin, false);
  assert.equal(lan.me.household.members.length, 2);
  assert.deepEqual(minh.home.items, lan.home.items);
  assert.ok(lan.home.items.some((i) => i.expiresOn === today()));
  assert.deepEqual([...new Set(lan.home.lists.map((l) => l.status))].sort(), ['done', 'draft', 'shopping']);
  assert.deepEqual(lan.home.leftovers.map((l) => [l.name, l.servings]), [['Canh bí đỏ nấu tôm', 2]]);
  assert.ok(lan.home.meals.some((m) => m.date === today()));
  assert.ok(lan.home.recipes.every((r) => r.steps && r.kind && r.ingredients.length));
  assert.ok(lan.home.conflicts.some((c) => c.kind === 'allergy') && lan.home.eating.every((e) => e.taste));
  const { periods, catalog } = lan.stats;
  assert.ok(periods.every((p) => p.spent > 100_000 && p.used.length), 'thống kê tháng nào cũng có số liệu');
  const kg = catalog.units.find((u) => u.name === 'kg').id;
  for (const p of periods) for (const b of p.bought) for (const a of b.amounts) assert.ok(a.unitId !== kg || a.quantity <= 30, `${a.quantity} kg`);
  assert.deepEqual([lan.home.favourites.length, minh.home.favourites.length], [2, 0]);
  const { data: { token } } = await s.call('POST', '/auth/login', { body: { email: ACCOUNTS[0].email, password: PASSWORD } });
  const reviews = (await s.call('GET', '/admin/reviews', { token })).data, { users } = (await s.call('GET', '/admin/users', { token })).data;
  assert.deepEqual([reviews.counts.new, reviews.items.some((i) => i.doubts?.length === 2)], [2, true]);
  assert.ok(users.some((u) => u.locked) && users.some((u) => !u.verified));
  assert.equal(Math.max(...lan.home.library.map((r) => r.homes)), 2, 'có món phổ biến để xem');
});

test('máy chủ đưa ra bản web, các đường dẫn dữ liệu vẫn như cũ', async () => {
  const webDir = fs.mkdtempSync(path.join(os.tmpdir(), 'dicho-web-'));
  fs.writeFileSync(path.join(webDir, 'index.html'), '<title>Đi chợ thông minh</title>');
  const server = createApp({ webDir }).listen(0, '127.0.0.1');
  await new Promise((r) => server.once('listening', r));
  const base = `http://127.0.0.1:${server.address().port}`;
  try {
    const page = await fetch(base);
    assert.equal(page.headers.get('cache-control'), 'no-cache');
    assert.match(await page.text(), /Đi chợ thông minh/);
    assert.equal((await fetch(`${base}/me`)).status, 401);
    assert.equal((await fetch(`${base}/health`)).status, 200);
  } finally {
    server.close();
    server.closeAllConnections();
    fs.rmSync(webDir, { recursive: true, force: true });
  }
});
