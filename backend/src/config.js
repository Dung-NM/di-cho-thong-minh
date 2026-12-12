import 'dotenv/config';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const env = process.env;

export const config = {
  // Máy ảo Android gọi vào 127.0.0.1 của máy tính qua địa chỉ 10.0.2.2.
  host: env.HOST || '127.0.0.1',
  port: Number(env.PORT) || 3000,
  databaseUrl: env.DATABASE_URL || '',
  // "memory://" dùng cho kiểm thử: dữ liệu mất khi tắt.
  dataDir: env.DATA_DIR || path.join(root, 'data', 'pgdata'),
  // Bản web của app (flutter build web). Chưa đóng gói thì máy chủ chỉ phục vụ app Android.
  webDir: env.WEB_DIR || path.join(root, '..', 'app', 'build', 'web'),
  timezone: 'Asia/Ho_Chi_Minh',
  // Gợi ý món bằng AI. Khóa chỉ nằm trong backend/.env hoặc biến môi trường; không có thì app xếp món theo luật.
  // Có khóa Gemini (bậc miễn phí) thì dùng Gemini, không thì dùng Claude.
  ai: {
    on: env.AI !== 'off' && Boolean(env.GEMINI_API_KEY || env.ANTHROPIC_API_KEY || env.ANTHROPIC_AUTH_TOKEN || env.AI === 'on'),
    provider: env.GEMINI_API_KEY ? 'gemini' : 'claude',
    geminiKey: env.GEMINI_API_KEY || '',
    get model() { return env.AI_MODEL || { gemini: 'gemini-3.5-flash-lite', claude: 'claude-haiku-5-5' }[this.provider]; },
  },
  // Chỉ in mã xác minh ra cửa sổ khi chạy trên máy, không bao giờ in trên máy chủ thật.
  printCodes: env.NODE_ENV !== 'production',
};
