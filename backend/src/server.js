import { createApp } from './app.js';
import { config } from './config.js';
import { push } from './lib/push.js';
import { closeDb, openDb } from './db/index.js';
import { changedForAll } from './services/changes.js';

await openDb();
const server = createApp().listen(config.port, config.host, (err) => {
  if (err) {
    console.error(err.code === 'EADDRINUSE' ? `Cổng ${config.port} đang được chương trình khác dùng` : err);
    process.exit(1);
  }
  console.log(`Máy chủ Đi chợ thông minh: http://${config.host}:${config.port}`);
  console.log(`Cơ sở dữ liệu: ${config.databaseUrl ? 'PostgreSQL server' : config.dataDir}`);
  const { brevoKey, smtp, from } = config.mail;
  if ((brevoKey || smtp) && !from) console.error('Email: thiếu MAIL_FROM nên thư sẽ không gửi được');
  else console.log(`Email: ${brevoKey ? 'gửi qua Brevo' : smtp ? `gửi qua ${smtp.host}` : 'chưa nối hộp thư'}`);
  if (!config.push.on) console.log('Thông báo đẩy: chưa nối Firebase');
  else push.ready().then(() => console.log('Thông báo đẩy: đã nối Firebase'), (e) => console.error('Thông báo đẩy: khóa Firebase không dùng được:', e.message));
});

for (const signal of ['SIGINT', 'SIGTERM']) {
  process.once(signal, () => {
    server.close(async () => {
      await closeDb();
      process.exit(0);
    });
    changedForAll(); // các máy đang chờ thay đổi được trả lời luôn, khỏi giữ máy chủ lại
    setTimeout(() => server.closeAllConnections(), 5000).unref();
  });
}
