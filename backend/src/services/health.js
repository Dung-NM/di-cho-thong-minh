// Tình trạng máy chủ cho quản trị viên.
import { one } from '../db/index.js';
import { report } from '../lib/metrics.js';

export async function health() {
  const from = performance.now();
  await one('SELECT 1 AS ok');
  const database = Math.round((performance.now() - from) * 10) / 10;
  const totals = await one(`SELECT (SELECT count(*) FROM users) AS users, (SELECT count(*) FROM households) AS households,
    (SELECT count(*) FROM shopping_lists) AS lists, (SELECT count(*) FROM fridge_items) AS items, pg_database_size(current_database()) AS bytes`);
  return { ...report(), database, memory: process.memoryUsage().rss, totals };
}
