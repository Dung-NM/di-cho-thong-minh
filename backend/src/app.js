import compression from 'compression';
import express from 'express';
import { config } from './config.js';
import { one } from './db/index.js';
import { ApiError } from './lib/errors.js';
import { measure, noteError } from './lib/metrics.js';
import { routes } from './routes.js';

export function createApp({ webDir = config.webDir } = {}) {
  const app = express();
  app.disable('x-powered-by');
  if (config.behindProxy) app.set('trust proxy', 1);
  app.use(compression()); // sóng ở chợ thường yếu
  app.use(express.json({ limit: '1mb' }));

  // Nơi đặt máy chủ gọi vài giây một lần. Không hỏi cơ sở dữ liệu, để Neon còn được ngủ mà không tốn giờ miễn phí.
  app.get('/alive', (_req, res) => res.json({ data: { status: 'ok' } }));

  // App gọi khi mở để biết máy chủ và cơ sở dữ liệu có sống không.
  app.get('/health', async (_req, res) => {
    await one('SELECT 1 AS ok');
    res.json({ data: { status: 'ok' } });
  });

  // Trình duyệt hỏi lại mỗi lần mở, để không giữ bản web cũ sau khi đóng gói lại.
  app.use(express.static(webDir, { cacheControl: false, setHeaders: (res) => res.setHeader('Cache-Control', 'no-cache') }));

  app.use(measure);
  app.use(routes());

  app.use((req) => {
    throw new ApiError(404, 'not_found', `Không có đường dẫn ${req.method} ${req.path}`);
  });

  // Thành công: { data }. Lỗi: { error: { code, message, field } }.
  // eslint-disable-next-line no-unused-vars
  app.use((err, req, res, _next) => {
    if (err instanceof ApiError) {
      return res.status(err.status).json({ error: { code: err.code, message: err.message, field: err.field } });
    }
    if (err.type === 'entity.parse.failed') {
      return res.status(400).json({ error: { code: 'bad_json', message: 'Dữ liệu gửi lên không đọc được', field: null } });
    }
    if (err.type === 'entity.too.large') {
      return res.status(413).json({ error: { code: 'too_large', message: 'Dữ liệu gửi lên quá lớn', field: null } });
    }
    noteError(err, req);
    console.error(err); // chi tiết chỉ ghi ở máy chủ, không gửi cho app
    res.status(500).json({ error: { code: 'server_error', message: 'Máy chủ gặp lỗi, bạn thử lại sau nhé', field: null } });
  });

  return app;
}
