// Mở bản demo trên laptop: đóng gói bản web nếu mã nguồn vừa đổi, bật máy chủ với dữ liệu mẫu, rồi mở trình duyệt.
//   npm run demo             giữ dữ liệu của lần demo trước
//   npm run demo -- --moi    xóa dữ liệu demo, tạo lại theo ngày hôm nay
//   thêm --khong-mo          không mở trình duyệt
import { spawn, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const appDir = path.join(root, 'app');
const webDir = path.join(appDir, 'build', 'web');
const dataDir = path.join(root, 'backend', 'data', 'demo'); // tách khỏi dữ liệu của npm start
const seededFile = `${dataDir}.json`; // chỉ có khi dữ liệu mẫu đã tạo xong trọn vẹn

// Đặt trước khi nạp config.js: demo luôn dùng cơ sở dữ liệu nhúng riêng, chỉ mở cho máy này.
Object.assign(process.env, { DATABASE_URL: '', DATA_DIR: dataDir, WEB_DIR: webDir, HOST: '127.0.0.1', NODE_ENV: 'development' });

const fresh = process.argv.includes('--moi');
const quiet = process.argv.includes('--khong-mo');
const port = Number(process.env.PORT) || 3000;
const url = `http://127.0.0.1:${port}`; // không dùng localhost: Windows thử IPv6 trước nên có khi chậm vài giây

const openBrowser = () => {
  if (!quiet) spawn('explorer.exe', [url], { detached: true, stdio: 'ignore' }).on('error', () => {}).unref();
};

/** Lần sửa gần nhất của mã nguồn app. */
function newest(...paths) {
  let latest = 0;
  for (const p of paths) {
    const stat = fs.statSync(p);
    latest = Math.max(latest, stat.isDirectory() ? newest(...fs.readdirSync(p).map((f) => path.join(p, f))) : stat.mtimeMs);
  }
  return latest;
}

function buildWeb() {
  const stamp = path.join(webDir, '.ban-dung');
  const source = String(newest(...['lib', 'assets', 'web', 'pubspec.yaml', 'pubspec.lock'].map((p) => path.join(appDir, p))));
  if (fs.existsSync(stamp) && fs.readFileSync(stamp, 'utf8') === source) return;
  console.log('Đang đóng gói bản web, lần đầu mất khoảng một phút…');
  // Bộ vẽ đi kèm luôn trong bản đóng gói để demo được cả khi không có mạng.
  const { status } = spawnSync('flutter build web --release --no-web-resources-cdn --no-wasm-dry-run', { cwd: appDir, shell: true, stdio: 'inherit' });
  if (status === 0) return fs.writeFileSync(stamp, source);
  if (!fs.existsSync(stamp)) throw new Error('Không đóng gói được bản web. Kiểm tra lệnh flutter đã cài và có trong PATH.');
  console.warn('\nKhông đóng gói được bản mới, dùng tạm bản web của lần trước.\n');
}

/** Đã có máy chủ của app ở cổng này chưa. */
async function running() {
  try {
    const res = await fetch(`${url}/health`, { signal: AbortSignal.timeout(3000) });
    return (await res.json()).data?.status === 'ok';
  } catch {
    return false;
  }
}

async function run() {
  if (await running()) {
    if (fresh) throw new Error('Máy chủ đang chạy. Đóng cửa sổ của nó trước rồi làm mới dữ liệu mẫu.');
    console.log(`Máy chủ đang chạy rồi: ${url}`);
    return openBrowser();
  }
  buildWeb();

  const { closeDb, openDb } = await import('../src/db/index.js');
  const { today } = await import('../src/rules/expiry.js');
  await openDb(); // mở được nghĩa là không ai khác đang dùng thư mục này
  if (fresh || !fs.existsSync(seededFile)) {
    await closeDb();
    fs.rmSync(seededFile, { force: true });
    fs.rmSync(dataDir, { recursive: true, force: true });
    await openDb();
  }

  const { createApp } = await import('../src/app.js');
  const server = createApp().listen(port, '127.0.0.1');
  await new Promise((resolve, reject) => {
    server.once('listening', resolve);
    server.once('error', (e) => reject(e.code === 'EADDRINUSE' ? new Error(`Cổng ${port} đang được chương trình khác dùng`) : e));
  });

  let closing = false;
  for (const signal of ['SIGINT', 'SIGTERM', 'SIGHUP', 'SIGBREAK']) {
    process.on(signal, async () => {
      if (closing) return;
      closing = true;
      server.close();
      server.closeAllConnections();
      await closeDb();
      process.exit(0);
    });
  }

  const { ACCOUNTS, PASSWORD, seedDemo } = await import('./demo_data.js');
  if (!fs.existsSync(seededFile)) {
    console.log('Đang tạo dữ liệu mẫu…');
    await seedDemo(url);
    fs.writeFileSync(seededFile, JSON.stringify({ day: today() }));
  }
  const { day } = JSON.parse(fs.readFileSync(seededFile, 'utf8'));

  console.log(`\n  App đang chạy ở ${url}\n`);
  for (const a of ACCOUNTS) console.log(`  ${a.email.padEnd(18)} mật khẩu ${PASSWORD}   ${a.about}`);
  if (day !== today()) console.log(`\n  Dữ liệu mẫu tạo từ ngày ${day}. Muốn hạn dùng và thực đơn khớp hôm nay thì đóng cửa sổ này rồi chạy "Lam moi du lieu mau.bat".`);
  console.log('\n  Mã xác minh khi tạo tài khoản mới sẽ hiện ở cửa sổ này.\n  Đóng cửa sổ này là tắt app.\n');
  openBrowser();
}

run().catch((e) => {
  console.error(`\n${e.message}\n`);
  process.exit(1);
});
