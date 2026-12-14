import fs from 'node:fs';
import { config } from '../config.js';

/** Kênh thông báo trên Android, app tạo sẵn (Reminders.kt). */
const CHANNEL = 'family';

/** Mã thiết bị đã chết: gỡ app hoặc đổi mã. Các lỗi khác có thể do mình gửi sai nên không xóa mã. */
const DEAD = new Set(['messaging/registration-token-not-registered', 'messaging/invalid-registration-token']);

/** Khóa là đường dẫn tới tệp, hoặc chính nội dung tệp (JSON hay base64) khi nơi đặt máy chủ chỉ cho đặt biến môi trường. */
function readKey({ keyFile, key }) {
  const raw = keyFile ? fs.readFileSync(keyFile, 'utf8') : key.trim();
  return JSON.parse(raw.trimStart().startsWith('{') ? raw : Buffer.from(raw, 'base64').toString('utf8'));
}

let opening = null;
async function open() {
  const [{ cert, initializeApp }, { getMessaging }] = await Promise.all([import('firebase-admin/app'), import('firebase-admin/messaging')]);
  return getMessaging(initializeApp({ credential: cert(readKey(config.push)) }));
}

/** Nơi duy nhất gửi thông báo đẩy, qua Firebase Cloud Messaging. */
export const push = {
  /** Mở sẵn lúc bật máy chủ để khóa sai thì biết ngay. */
  ready: () => (opening ??= open()),

  /** Trả về những mã thiết bị không còn dùng được. `data` chỉ nhận chuỗi. */
  async deliver(tokens, { title, body, data }) {
    if (!config.push.on) return [];
    const { responses } = await (await push.ready()).sendEachForMulticast({
      tokens,
      notification: { title, body },
      data,
      android: { priority: 'high', notification: { channelId: CHANNEL } },
    });
    const failed = responses.flatMap((r, i) => (r.success ? [] : [{ token: tokens[i], code: r.error?.code }]));
    for (const { code } of failed) if (!DEAD.has(code)) console.error('[thông báo] Firebase không nhận:', code);
    return failed.filter((f) => DEAD.has(f.code)).map((f) => f.token);
  },
};
