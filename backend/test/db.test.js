import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { closeDb, one, openDb, query, tx } from '../src/db/index.js';
import { createApp } from '../src/app.js';

let server, base, u, h, unit, cat, food;
const id = async (sql, p) => (await one(sql, p)).id;
const rejects = (sql, p, code) => assert.rejects(query(sql, p), (e) => e.code === code || assert.fail(`mong mã ${code}, nhận ${e.code}: ${e.message}`));
const CHECK = '23514', UNIQUE = '23505', FK = '23503';

before(async () => {
  await openDb({ databaseUrl: '', dataDir: 'memory://' });
  u = await id("INSERT INTO users (name, email, password_hash) VALUES ('Lan', 'lan@example.com', 'x') RETURNING id");
  h = await id("INSERT INTO households (name, owner_id) VALUES ('Nhà mình', $1) RETURNING id", [u]);
  await query('INSERT INTO household_members (user_id, household_id) VALUES ($1, $2)', [u, h]);
  unit = await id("SELECT id FROM units WHERE name = 'g'");
  cat = await id("SELECT id FROM categories WHERE name = 'Thịt'");
  food = await id("INSERT INTO foods (name, category_id, unit_id) VALUES ('Thịt bò', $1, $2) RETURNING id", [cat, unit]);
  server = createApp().listen(0, '127.0.0.1');
  await new Promise((r) => server.once('listening', r));
  base = `http://127.0.0.1:${server.address().port}`;
});
after(async () => {
  server.close();
  server.closeAllConnections();
  await closeDb();
});

test('máy chủ trả lời khi còn sống', async () => {
  const r = await fetch(`${base}/health`);
  assert.equal(r.status, 200);
  assert.deepEqual(await r.json(), { data: { status: 'ok' } });
});

test('đường dẫn lạ và dữ liệu hỏng trả lỗi có cấu trúc, không lộ chi tiết', async () => {
  const a = await fetch(`${base}/khong-co`);
  assert.equal(a.status, 401, 'chưa đăng nhập thì không cho biết đường dẫn nào có thật');
  const b = await fetch(`${base}/health`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: '{hỏng' });
  assert.equal(b.status, 400);
  assert.equal((await b.json()).error.code, 'bad_json');
});

test('email trùng nhau dù khác chữ hoa', () => rejects("INSERT INTO users (name, email, password_hash) VALUES ('A', 'LAN@example.com', 'x')", [], UNIQUE));

test('BR-06: một người không vào được hai gia đình', async () => {
  const h2 = await id("INSERT INTO households (name, owner_id) VALUES ('Nhà khác', $1) RETURNING id", [u]);
  await rejects('INSERT INTO household_members (user_id, household_id) VALUES ($1, $2)', [u, h2], UNIQUE);
});

test('BR-04: ngưỡng nhắc chỉ từ 1 đến 14', async () => {
  for (const d of [0, 15]) await rejects('UPDATE households SET warn_days = $1', [d], CHECK);
  assert.equal((await one('SELECT warn_days FROM households WHERE id = $1', [h])).warn_days, 3);
});

test('đơn vị khối lượng phải có hệ số, đơn vị đếm thì không', async () => {
  await rejects("INSERT INTO units (name, kind) VALUES ('tạ', 'mass')", [], CHECK);
  await rejects("INSERT INTO units (name, kind, factor) VALUES ('thùng', 'count', 1)", [], CHECK);
});

test('BR-14: món riêng trùng tên được giữa hai nhà, không trùng trong một nhà', async () => {
  const sql = "INSERT INTO foods (name, category_id, unit_id, household_id) VALUES ($1, $2, $3, $4)";
  const h2 = await id("INSERT INTO households (name, owner_id) VALUES ('Nhà B', $1) RETURNING id", [u]);
  await query(sql, ['Rau dền', cat, unit, h]);
  await query(sql, ['Rau dền', cat, unit, h2]);
  await rejects(sql, [' rau dền ', cat, unit, h], UNIQUE);
});

test('BR-08: không xóa được đơn vị và thực phẩm đang dùng', async () => {
  await query("INSERT INTO fridge_items (household_id, food_id, quantity, unit_id, location, stored_on) VALUES ($1, $2, 200, $3, 'cool', CURRENT_DATE)", [h, food, unit]);
  await rejects('DELETE FROM units WHERE id = $1', [unit], FK);
  await rejects('DELETE FROM foods WHERE id = $1', [food], FK);
});

test('đồ trong tủ: số lượng dương, có hạn thì phải có nguồn gốc của hạn', async () => {
  const sql = "INSERT INTO fridge_items (household_id, food_id, quantity, unit_id, location, stored_on, expires_on, expiry_source) VALUES ($1, $2, $3, $4, 'cool', CURRENT_DATE, $5, $6) RETURNING expires_on, quantity";
  await rejects(sql, [h, food, 0, unit, null, null], CHECK);
  await rejects(sql, [h, food, 1, unit, '2026-12-30', null], CHECK);
  assert.deepEqual(await one(sql, [h, food, 1.5, unit, '2026-12-30', 'estimated']), { expires_on: '2026-12-30', quantity: 1.5 });
});

test('BR-07: danh sách chỉ có bốn trạng thái và ngày cuối không trước ngày đầu', async () => {
  const sql = 'INSERT INTO shopping_lists (household_id, name, starts_on, ends_on, status) VALUES ($1, $2, $3, $4, $5)';
  await rejects(sql, [h, 'A', '2026-12-28', '2026-12-27', 'draft'], CHECK);
  await rejects(sql, [h, 'A', '2026-12-27', '2026-12-27', 'paused'], CHECK);
});

test('BR-11: mỗi người chỉ có một thông báo mỗi ngày', async () => {
  const sql = "INSERT INTO notifications (user_id, kind, for_date, body) VALUES ($1, 'expiry', '2026-12-27', 'x')";
  await query(sql, [u]);
  await rejects(sql, [u], UNIQUE);
});

test('xóa gia đình thì dọn sạch dữ liệu của gia đình đó, danh mục chung còn nguyên', async () => {
  const hx = await id("INSERT INTO households (name, owner_id) VALUES ('Tạm', $1) RETURNING id", [u]);
  const f = await id("INSERT INTO foods (name, category_id, unit_id, household_id) VALUES ('Riêng', $1, $2, $3) RETURNING id", [cat, unit, hx]);
  await query("INSERT INTO fridge_items (household_id, food_id, quantity, unit_id, location, stored_on) VALUES ($1, $2, 1, $3, 'cool', CURRENT_DATE)", [hx, f, unit]);
  const l = await id("INSERT INTO shopping_lists (household_id, name, starts_on, ends_on) VALUES ($1, 'x', '2026-12-27', '2026-12-27') RETURNING id", [hx]);
  await query('INSERT INTO shopping_items (list_id, food_id, quantity, unit_id) VALUES ($1, $2, 1, $3)', [l, f, unit]);
  await query('DELETE FROM households WHERE id = $1', [hx]);
  assert.equal(await one('SELECT 1 FROM foods WHERE id = $1', [f]), null);
  assert.equal(await one('SELECT 1 FROM shopping_lists WHERE id = $1', [l]), null);
  assert.ok(await one('SELECT 1 FROM foods WHERE id = $1', [food]));
});

test('giao dịch lỗi thì trả lại như cũ, kể cả khi lồng nhau', async () => {
  await assert.rejects(tx(async () => {
    await query("INSERT INTO categories (name) VALUES ('Tạm')");
    await tx(() => query("INSERT INTO categories (name) VALUES ('Thịt')"));
  }));
  assert.equal(await one("SELECT 1 FROM categories WHERE name = 'Tạm'"), null);
});

test('tắt máy chủ mở lại thì dữ liệu còn, cấu trúc không dựng lại lần hai', async () => {
  // Cơ sở dữ liệu là một phiên dùng chung nên thử trong tiến trình riêng.
  const { spawnSync } = await import('node:child_process');
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'dctm-'));
  const run = (code) => {
    const r = spawnSync(process.execPath, ['--input-type=module', '-e', `import { openDb, closeDb, query } from './src/db/index.js'; await openDb({ databaseUrl: '', dataDir: process.env.T }); ${code}; await closeDb();`], { encoding: 'utf8', env: { ...process.env, T: path.join(dir, 'db') } });
    assert.equal(r.status, 0, r.stderr);
    return r.stdout.trim();
  };
  try {
    run("await query(\"INSERT INTO categories (name) VALUES ('Còn đây')\")");
    assert.equal(run("console.log((await query('SELECT name FROM categories ORDER BY id DESC'))[0].name, (await query('SELECT name FROM categories')).length, (await query('SELECT name FROM schema_migrations')).length)"), `Còn đây 8 ${fs.readdirSync(new URL('../src/db/migrations', import.meta.url)).length}`);
    const second = run("const e = await import('node:child_process'); const r = e.spawnSync(process.execPath, ['scripts/admin.js', 'a@example.com'], { encoding: 'utf8', env: { ...process.env, DATABASE_URL: '', DATA_DIR: process.env.T } }); console.log(r.status, r.stderr)");
    assert.match(second, /^1 .*đang được mở bởi tiến trình/, 'hai tiến trình không được cùng mở một cơ sở dữ liệu');
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});
