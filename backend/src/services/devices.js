// Thông báo đẩy tới điện thoại của từng người.
import { query, tx } from '../db/index.js';
import { readText } from '../lib/input.js';
import { push } from '../lib/push.js';
import { hashToken } from '../lib/secrets.js';

/** Mỗi phiên một điện thoại. Máy vừa đổi người đăng nhập thì mã của máy chuyển sang phiên mới. */
export async function register(sessionToken, body) {
  const token = readText(body, 'token', { max: 4096, empty: 'Thiếu mã thiết bị' });
  await tx(async () => {
    const [session] = await query('SELECT id FROM sessions WHERE token_hash = $1', [hashToken(sessionToken)]);
    if (!session) return; // vừa đăng xuất
    await query('DELETE FROM devices WHERE session_id = $1 AND push_token <> $2', [session.id, token]);
    await query('INSERT INTO devices (push_token, session_id) VALUES ($1, $2) ON CONFLICT (push_token) DO UPDATE SET session_id = EXCLUDED.session_id', [token, session.id]);
  });
}

/** Gửi tới mọi điện thoại của một người. Gọi xong không cần chờ, và không bao giờ ném lỗi: thông báo hỏng không được làm hỏng việc chính. */
export async function notify(userId, message) {
  try {
    const rows = await query(
      `SELECT d.push_token AS token FROM devices d JOIN sessions s ON s.id = d.session_id JOIN users u ON u.id = s.user_id
        WHERE s.user_id = $1 AND s.expires_at > $2 AND u.locked_at IS NULL`,
      [userId, new Date()],
    );
    if (!rows.length) return;
    const dead = await push.deliver(rows.map((r) => r.token), message);
    if (dead.length) await query('DELETE FROM devices WHERE push_token = ANY($1::text[])', [dead]);
  } catch (e) {
    console.error('[thông báo] gửi lỗi:', e.message);
  }
}
