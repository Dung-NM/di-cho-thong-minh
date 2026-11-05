import crypto from 'node:crypto';
import { promisify } from 'node:util';

const scrypt = promisify(crypto.scrypt);
const COST = { N: 2 ** 15, r: 8, p: 1, maxmem: 64 * 1024 * 1024 };

/** Băm mật khẩu hoặc mã. Muối ngẫu nhiên nằm cùng chuỗi kết quả. */
export async function hashSecret(secret) {
  const salt = crypto.randomBytes(16);
  const key = await scrypt(secret, salt, 32, COST);
  return `${salt.toString('base64')}.${key.toString('base64')}`;
}

const nobody = hashSecret(crypto.randomUUID());

/** So khớp. Không có gì để so (stored rỗng) vẫn tính đủ lâu, để thời gian trả lời không lộ email nào tồn tại. */
export async function matchesSecret(secret, stored) {
  const [salt, key] = (stored ?? (await nobody)).split('.').map((s) => Buffer.from(s, 'base64'));
  const same = crypto.timingSafeEqual(await scrypt(secret, salt, 32, COST), key);
  return same && Boolean(stored);
}

export const newToken = () => crypto.randomBytes(32).toString('base64url');
/** Token đủ ngẫu nhiên nên băm nhanh là đủ; cơ sở dữ liệu lộ thì cũng không dùng được để đăng nhập. */
export const hashToken = (token) => crypto.createHash('sha256').update(token).digest('hex');
export const newCode = () => String(crypto.randomInt(0, 1_000_000)).padStart(6, '0');
