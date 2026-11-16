import { one, query } from '../db/index.js';

/** Điện thoại có thể mất mạng lâu rồi mới gửi lại, nên giữ mã đủ lâu. */
const KEEP = '60 days';

/**
 * Làm `run` đúng một lần cho mỗi mã, dù app gửi lại hay hai lần gửi tới cùng lúc. Gọi trong một giao dịch:
 * việc bị từ chối thì mã cũng không được ghi, sửa xong gửi lại vẫn được. `run` có thể trả về một số để lần gửi lại nhận đúng số đó.
 */
export async function once(household, key, run) {
  await query(`DELETE FROM done_requests WHERE household_id = $1 AND done_at < now() - INTERVAL '${KEEP}'`, [household.id]);
  const mine = await one('INSERT INTO done_requests (household_id, key) VALUES ($1, $2) ON CONFLICT DO NOTHING RETURNING key', [household.id, key]);
  if (!mine) return (await one('SELECT result FROM done_requests WHERE household_id = $1 AND key = $2', [household.id, key])).result;
  const result = (await run()) ?? null;
  if (result !== null) await query('UPDATE done_requests SET result = $3 WHERE household_id = $1 AND key = $2', [household.id, key, result]);
  return result;
}
