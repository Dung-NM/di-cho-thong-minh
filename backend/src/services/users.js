// Quản lý tài khoản (FR-17): xem, tạo, sửa, khóa, xóa. Quyền quản trị chỉ cấp bằng lệnh trên máy chủ, không cấp từ app.
import { one, query, tx } from '../db/index.js';
import { fail } from '../lib/errors.js';
import { readBool, readEmail, readId, readText } from '../lib/input.js';
import { hashSecret, newToken } from '../lib/secrets.js';
import { issueCode } from './accounts.js';

const PAGE = 50;
const STATES = { locked: 'u.locked_at IS NOT NULL', unverified: 'u.email_verified_at IS NULL' };

const USERS = `SELECT u.id, u.name, u.email, u.system_role = 'admin' AS "isAdmin", u.email_verified_at IS NOT NULL AS verified, u.locked_at IS NOT NULL AS locked, u.created_at AS "createdAt",
    h.name AS household, COALESCE(h.owner_id = u.id, FALSE) AS "isOwner",
    (SELECT count(*) FROM household_members x WHERE x.household_id = h.id) AS "householdSize"
  FROM users u LEFT JOIN household_members m ON m.user_id = u.id LEFT JOIN households h ON h.id = m.household_id`;

/** Mới nhất trước, mỗi lần tối đa 50 người; nhiều hơn thì tìm theo tên hoặc email. */
export async function list({ q, state }) {
  const text = typeof q === 'string' ? q.normalize('NFC').trim().toLowerCase().slice(0, 100) : '';
  const where = `WHERE ($1 = '' OR strpos(lower(u.name), $1) > 0 OR strpos(lower(u.email), $1) > 0) AND ${STATES[state] ?? 'TRUE'}`;
  const { n } = await one(`SELECT count(*) AS n FROM users u ${where}`, [text]);
  return { total: n, users: await query(`${USERS} ${where} ORDER BY u.id DESC LIMIT ${PAGE}`, [text]) };
}

const taken = () => fail(409, 'email_taken', 'Email này đã có tài khoản', 'email');
async function unique(run) {
  try {
    return await run();
  } catch (e) {
    if (e.code === '23505') taken();
    throw e;
  }
}

const readName = (body) => readText(body, 'name', { max: 50, empty: 'Nhập tên' });

/** Quản trị viên không đặt và không biết mật khẩu: chủ email nhận mã rồi tự đặt qua Quên mật khẩu. */
export async function create(body) {
  const name = readName(body), email = readEmail(body);
  const hash = await hashSecret(newToken());
  const user = await unique(() => one('INSERT INTO users (name, email, password_hash) VALUES ($1, $2, $3) RETURNING *', [name, email, hash]));
  await issueCode(user, 'reset');
  return user.id;
}

/** Người được phép đụng tới: không phải chính mình, không phải quản trị viên khác. */
async function target(admin, id) {
  const user = await one('SELECT * FROM users WHERE id = $1 FOR UPDATE', [readId(id)]);
  if (!user) fail(404, 'not_found', 'Tài khoản này không còn nữa');
  if (user.id !== admin.id && user.system_role === 'admin') fail(403, 'is_admin', 'Không sửa được tài khoản quản trị viên khác');
  return user;
}

const notSelf = (admin, user, what) => user.id === admin.id && fail(409, 'is_self', `Bạn không tự ${what} của mình ở đây được`);
const signOut = (user) => query('DELETE FROM sessions WHERE user_id = $1', [user.id]);

/** Đổi email thì phải xác minh lại, kẻo gõ nhầm là đưa tài khoản cho người khác. */
export const update = (admin, id, body) => unique(() => tx(async () => {
  const name = readName(body), email = readEmail(body);
  const user = await target(admin, id);
  if (user.email.toLowerCase() === email) return query('UPDATE users SET name = $2 WHERE id = $1', [user.id, name]);
  notSelf(admin, user, 'đổi email');
  await query('UPDATE users SET name = $2, email = $3, email_verified_at = NULL WHERE id = $1', [user.id, name, email]);
  await query('DELETE FROM email_codes WHERE user_id = $1', [user.id]);
  await signOut(user);
}));

export const setLocked = (admin, id, body) => tx(async () => {
  const locked = readBool(body, 'locked');
  const user = await target(admin, id);
  notSelf(admin, user, 'khóa tài khoản');
  await query('UPDATE users SET locked_at = CASE WHEN $2 THEN COALESCE(locked_at, now()) END WHERE id = $1', [user.id, locked]);
  if (locked) await signOut(user);
});

/** Chủ hộ bị xóa thì người vào nhà sớm nhất thành chủ hộ; nhà không còn ai thì xóa cả nhà. */
export const remove = (admin, id) => tx(async () => {
  const user = await target(admin, id);
  notSelf(admin, user, 'xóa tài khoản');
  for (const home of await query('SELECT id FROM households WHERE owner_id = $1 FOR UPDATE', [user.id])) {
    const next = await one('SELECT user_id AS id FROM household_members WHERE household_id = $1 AND user_id <> $2 ORDER BY joined_at, user_id LIMIT 1', [home.id, user.id]);
    if (next) await query('UPDATE households SET owner_id = $2 WHERE id = $1', [home.id, next.id]);
    else await query('DELETE FROM households WHERE id = $1', [home.id]);
  }
  await query('DELETE FROM users WHERE id = $1', [user.id]);
});
