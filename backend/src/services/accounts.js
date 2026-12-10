// Tài khoản (FR-01): đăng ký, xác minh email, đăng nhập, đặt lại mật khẩu.
import { one, query, tx } from '../db/index.js';
import { fail } from '../lib/errors.js';
import { readCode, readEmail, readNewPassword, readPassword, readText } from '../lib/input.js';
import { Limiter } from '../lib/limiter.js';
import { mailer } from '../lib/mailer.js';
import { hashSecret, hashToken, matchesSecret, newCode, newToken } from '../lib/secrets.js';

const MINUTE = 60_000;
const CODE_TTL = 15 * MINUTE;
const CODE_ATTEMPTS = 5;
const SESSION_TTL = 90 * 24 * 60 * MINUTE;

// Chặn dò mật khẩu: theo email trên từng máy, theo từng máy, và theo email trên mọi máy.
const limits = {
  loginPair: new Limiter({ max: 5, windowMs: 15 * MINUTE }),
  loginIp: new Limiter({ max: 50, windowMs: 15 * MINUTE }),
  loginEmail: new Limiter({ max: 50, windowMs: 15 * MINUTE }),
  sendGap: new Limiter({ max: 1, windowMs: MINUTE }),
  sendHour: new Limiter({ max: 5, windowMs: 60 * MINUTE }),
  sendIp: new Limiter({ max: 30, windowMs: 60 * MINUTE }),
};
export const resetLimits = () => Object.values(limits).forEach((l) => l.clear());

const findUser = (email) => one('SELECT * FROM users WHERE lower(email) = $1', [email]);
const at = (ms) => new Date(Date.now() + ms);
const waitText = (s) => (s < 60 ? `${s} giây` : `${Math.ceil(s / 60)} phút`);

/** Đếm cả khi email không có tài khoản, nên câu trả lời không cho biết email có tồn tại hay không. */
const sendWait = (purpose, email, ip) =>
  Math.max(limits.sendGap.waitSeconds(`${purpose}|${email}`), limits.sendHour.waitSeconds(`${purpose}|${email}`), limits.sendIp.waitSeconds(ip));

function takeSendSlot(purpose, email, ip) {
  const wait = sendWait(purpose, email, ip);
  if (wait) fail(429, 'too_many', `Bạn đợi ${waitText(wait)} rồi gửi lại mã nhé`);
  limits.sendGap.hit(`${purpose}|${email}`);
  limits.sendHour.hit(`${purpose}|${email}`);
  limits.sendIp.hit(ip);
}

export async function issueCode(user, purpose) {
  const code = newCode();
  const hash = await hashSecret(code);
  await tx(async () => {
    await query('DELETE FROM email_codes WHERE user_id = $1 AND purpose = $2', [user.id, purpose]); // chỉ mã mới nhất còn dùng được
    await query('INSERT INTO email_codes (user_id, purpose, code_hash, expires_at) VALUES ($1, $2, $3, $4)', [user.id, purpose, hash, at(CODE_TTL)]);
  });
  // Không chờ gửi xong: thư chậm hay lỗi không được làm lộ email nào có tài khoản.
  mailer.send({ to: user.email, purpose, code }).catch((e) => console.error('[email] gửi mã lỗi:', e.message));
}

const badCode = () => fail(400, 'bad_code', 'Mã chưa đúng hoặc đã hết hạn. Bạn kiểm tra lại, hoặc bấm Gửi lại mã.', 'code');

/** Trả về id của mã đúng. Lần thử được trừ trước khi so và không hoàn lại, nên gửi dồn nhiều lần cũng chỉ được 5 lần. */
async function checkCode(user, purpose, code) {
  const row = user && (await one(
    `UPDATE email_codes SET attempts = attempts + 1
      WHERE user_id = $1 AND purpose = $2 AND used_at IS NULL AND attempts < $3 AND expires_at > $4
      RETURNING id, code_hash`,
    [user.id, purpose, CODE_ATTEMPTS, new Date()],
  ));
  if (!(await matchesSecret(code, row?.code_hash))) badCode();
  return row.id;
}

async function useCode(id) {
  const used = await one('UPDATE email_codes SET used_at = $2 WHERE id = $1 AND used_at IS NULL RETURNING id', [id, new Date()]);
  if (!used) badCode(); // hai yêu cầu cùng lúc: chỉ một cái dùng được mã
}

async function openSession(userId) {
  const token = newToken();
  await query('DELETE FROM sessions WHERE user_id = $1 AND expires_at <= $2', [userId, new Date()]);
  await query('INSERT INTO sessions (user_id, token_hash, expires_at) VALUES ($1, $2, $3)', [userId, hashToken(token), at(SESSION_TTL)]);
  return token;
}

const lockedOut = () => fail(403, 'locked', 'Tài khoản này đang bị khóa.');

export async function register(body, ip) {
  const name = readText(body, 'name', { max: 50, empty: 'Nhập tên để người nhà nhận ra bạn' });
  const email = readEmail(body);
  const password = readNewPassword(body);
  const existing = await findUser(email);
  if (existing?.email_verified_at) fail(409, 'email_taken', 'Email này đã có tài khoản. Bạn quay lại đăng nhập nhé.', 'email');
  if (existing?.locked_at) lockedOut();

  const hash = await hashSecret(password);
  // Chưa xác minh thì đăng ký lại được: có thể lần trước gõ nhầm, hoặc người khác đã gõ email này.
  const user = await one(
    `INSERT INTO users (name, email, password_hash) VALUES ($1, $2, $3)
     ON CONFLICT ((lower(email))) DO UPDATE SET name = EXCLUDED.name, password_hash = EXCLUDED.password_hash
       WHERE users.email_verified_at IS NULL
     RETURNING *`,
    [name, email, hash],
  );
  if (!user) fail(409, 'email_taken', 'Email này đã có tài khoản. Bạn quay lại đăng nhập nhé.', 'email');
  // Vừa gửi mã xong thì mã đó vẫn dùng được, không gửi thêm.
  if (!sendWait('verify', email, ip)) {
    takeSendSlot('verify', email, ip);
    await issueCode(user, 'verify');
  }
  return { email, resendIn: sendWait('verify', email, ip) };
}

/** Cần cả mật khẩu: nếu người khác đăng ký đè bằng email của mình thì mã của mình không kích hoạt mật khẩu của họ. */
export async function verifyEmail(body) {
  const email = readEmail(body);
  const code = readCode(body);
  const user = await findUser(email);
  if (user?.locked_at) lockedOut();
  const pending = user && !user.email_verified_at ? user : null;
  const codeId = await checkCode(pending, 'verify', code);
  if (!(await matchesSecret(readPassword(body), pending.password_hash))) badCode();
  return tx(async () => {
    await useCode(codeId);
    const done = await one('UPDATE users SET email_verified_at = $2 WHERE id = $1 AND password_hash = $3 RETURNING id', [pending.id, new Date(), pending.password_hash]);
    if (!done) badCode();
    return { token: await openSession(pending.id) };
  });
}

export async function resendCode(body, ip) {
  const email = readEmail(body);
  const purpose = body?.purpose === 'reset' ? 'reset' : 'verify';
  takeSendSlot(purpose, email, ip);
  const user = await findUser(email);
  const wanted = user && !user.locked_at && (purpose === 'reset' || !user.email_verified_at);
  if (wanted) await issueCode(user, purpose);
  return { email, resendIn: sendWait(purpose, email, ip) };
}

export async function login(body, ip) {
  const email = readEmail(body);
  const pair = `${email}|${ip}`;
  const wait = Math.max(limits.loginPair.waitSeconds(pair), limits.loginIp.waitSeconds(ip), limits.loginEmail.waitSeconds(email));
  if (wait) fail(429, 'too_many', `Bạn thử sai nhiều lần quá. Đợi ${waitText(wait)} rồi thử lại, hoặc bấm Quên mật khẩu.`);
  // Đếm trước khi so mật khẩu để nhiều yêu cầu cùng lúc không vượt được giới hạn.
  limits.loginPair.hit(pair);
  limits.loginIp.hit(ip);
  limits.loginEmail.hit(email);

  const user = await findUser(email);
  if (!(await matchesSecret(readPassword(body), user?.password_hash))) fail(401, 'bad_login', 'Email hoặc mật khẩu chưa đúng', 'password');
  limits.loginPair.clear(pair);
  if (user.locked_at) lockedOut();
  if (!user.email_verified_at) {
    if (!sendWait('verify', email, ip)) {
      takeSendSlot('verify', email, ip);
      await issueCode(user, 'verify');
    }
    fail(403, 'unverified', 'Bạn cần xác minh email trước');
  }
  return { token: await openSession(user.id) };
}

export async function resetPassword(body) {
  const email = readEmail(body);
  const code = readCode(body);
  const password = readNewPassword(body);
  const user = await findUser(email);
  const codeId = await checkCode(user?.locked_at ? null : user, 'reset', code);
  const hash = await hashSecret(password);
  await tx(async () => {
    await useCode(codeId);
    // Nhận được mã nghĩa là email đúng của người này, nên coi như đã xác minh.
    await query('UPDATE users SET password_hash = $2, email_verified_at = COALESCE(email_verified_at, $3) WHERE id = $1', [user.id, hash, new Date()]);
    await query('DELETE FROM sessions WHERE user_id = $1', [user.id]); // mọi máy phải đăng nhập lại
  });
  limits.loginEmail.clear(email);
  return {};
}

/** Người dùng của token, hoặc null. Đọc lại mỗi yêu cầu nên khóa tài khoản hay đăng xuất có tác dụng ngay. */
export async function userOfToken(token) {
  if (!token) return null;
  return one(
    `SELECT u.id, u.name, u.email, u.system_role FROM sessions s JOIN users u ON u.id = s.user_id
      WHERE s.token_hash = $1 AND s.expires_at > $2 AND u.locked_at IS NULL`,
    [hashToken(token), new Date()],
  );
}

export const logout = (token) => query('DELETE FROM sessions WHERE token_hash = $1', [hashToken(token)]);
