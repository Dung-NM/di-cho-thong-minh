// Truy cập PostgreSQL. Có DATABASE_URL thì nối tới máy chủ PostgreSQL,
// không có thì chạy PostgreSQL nhúng (PGlite) ngay trong tiến trình.
import fs from 'node:fs';
import path from 'node:path';
import { AsyncLocalStorage } from 'node:async_hooks';
import { fileURLToPath } from 'node:url';
import { config } from '../config.js';

const migrationsDir = path.join(path.dirname(fileURLToPath(import.meta.url)), 'migrations');
const current = new AsyncLocalStorage(); // kết nối của giao dịch đang chạy

// BIGINT, NUMERIC -> number; DATE giữ nguyên 'YYYY-MM-DD' để không lệch múi giờ.
const INT8 = 20, NUMERIC = 1700, DATE = 1082;

let driver = null;

/**
 * PGlite không chịu được hai tiến trình cùng mở một thư mục, dữ liệu sẽ hỏng.
 * Giữ một tệp khóa ghi số tiến trình; tiến trình đó không còn sống thì khóa coi như bỏ.
 */
function lockDir(dataDir) {
  const file = `${dataDir}.lock`;
  const alive = (pid) => {
    try {
      process.kill(pid, 0);
      return true;
    } catch (e) {
      return e.code === 'EPERM';
    }
  };
  for (;;) {
    try {
      fs.writeFileSync(file, String(process.pid), { flag: 'wx' });
      return () => fs.rmSync(file, { force: true });
    } catch (e) {
      if (e.code !== 'EEXIST') throw e;
      const pid = Number(fs.readFileSync(file, 'utf8'));
      if (pid > 0 && alive(pid)) throw new Error(`Cơ sở dữ liệu đang được mở bởi tiến trình ${pid}. Tắt máy chủ rồi chạy lại. Nếu chắc chắn không có gì đang chạy, xóa tệp ${file}`);
      fs.rmSync(file, { force: true });
    }
  }
}

async function openEmbedded(dataDir) {
  const { PGlite } = await import('@electric-sql/pglite');
  const inMemory = dataDir.startsWith('memory://');
  if (!inMemory) fs.mkdirSync(dataDir, { recursive: true });
  const unlock = inMemory ? () => {} : lockDir(dataDir);
  const db = new PGlite(dataDir, { parsers: { [INT8]: Number, [NUMERIC]: Number, [DATE]: (v) => v } });
  try {
    await db.waitReady;
  } catch (e) {
    unlock();
    throw e;
  }
  return {
    query: (sql, params) => db.query(sql, params),
    transaction: (fn) => db.transaction((t) => fn({ query: (s, p) => t.query(s, p), exec: (s) => t.exec(s) })),
    close: () => db.close().finally(unlock),
  };
}

async function openServer(url) {
  const pg = (await import('pg')).default;
  pg.types.setTypeParser(INT8, Number);
  pg.types.setTypeParser(NUMERIC, Number);
  pg.types.setTypeParser(DATE, (v) => v);
  const pool = new pg.Pool({ connectionString: url, max: 10, idleTimeoutMillis: 30_000 });
  // Dịch vụ PostgreSQL trên mạng hay đóng kết nối nhàn rỗi: ghi lại, không để sập tiến trình.
  pool.on('error', (e) => console.warn('[db] kết nối nhàn rỗi bị đóng:', e.message));
  return {
    query: (sql, params) => pool.query(sql, params),
    transaction: async (fn) => {
      const client = await pool.connect();
      try {
        await client.query('BEGIN');
        const out = await fn({ query: (s, p) => client.query(s, p), exec: (s) => client.query(s) });
        await client.query('COMMIT');
        return out;
      } catch (e) {
        await client.query('ROLLBACK').catch(() => {});
        throw e;
      } finally {
        client.release();
      }
    },
    close: () => pool.end(),
  };
}

/** Chạy các tệp trong migrations/ chưa từng chạy, theo thứ tự tên. */
async function migrate() {
  await driver.query('CREATE TABLE IF NOT EXISTS schema_migrations (name TEXT PRIMARY KEY, ran_at TIMESTAMPTZ NOT NULL DEFAULT now())');
  const done = new Set((await driver.query('SELECT name FROM schema_migrations')).rows.map((r) => r.name));
  for (const name of fs.readdirSync(migrationsDir).filter((f) => f.endsWith('.sql')).sort()) {
    if (done.has(name)) continue;
    const sql = fs.readFileSync(path.join(migrationsDir, name), 'utf8');
    await driver.transaction(async (t) => {
      await t.exec(sql);
      await t.query('INSERT INTO schema_migrations (name) VALUES ($1)', [name]);
    });
  }
}

export async function openDb({ databaseUrl = config.databaseUrl, dataDir = config.dataDir } = {}) {
  if (driver) throw new Error('Cơ sở dữ liệu đã mở');
  driver = databaseUrl ? await openServer(databaseUrl) : await openEmbedded(dataDir);
  try {
    // Kiểu "C" không đổi được chữ hoa có dấu, khi đó "ĐẬU PHỤ" và "Đậu phụ" thành hai món khác nhau.
    if (!(await query("SELECT lower('ĐẬU') = 'đậu' AS ok"))[0].ok) throw new Error('Cơ sở dữ liệu này không hiểu chữ có dấu. Tạo lại với LC_CTYPE là C.UTF-8 hoặc en_US.UTF-8.');
    await migrate();
  } catch (e) {
    await closeDb();
    throw e;
  }
}

export async function closeDb() {
  const d = driver;
  driver = null;
  await d?.close();
}

/** Chạy SQL, tự dùng giao dịch đang mở nếu có. Trả về mảng dòng. */
export async function query(sql, params = []) {
  const conn = current.getStore() || driver;
  if (!conn) throw new Error('Cơ sở dữ liệu chưa mở');
  return (await conn.query(sql, params)).rows;
}

export const one = async (sql, params) => (await query(sql, params))[0] ?? null;

/** Chạy fn trong một giao dịch; gọi lồng nhau thì dùng chung giao dịch ngoài. */
export const tx = (fn) => (current.getStore() ? fn() : driver.transaction((conn) => current.run(conn, fn)));
