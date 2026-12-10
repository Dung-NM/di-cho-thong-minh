// Đo thời gian trả lời của từng đường dẫn, giữ trong bộ nhớ. Khởi động lại máy chủ thì đo lại từ đầu.
// Chỉ giữ mẫu đường dẫn (/household/lists/:id) và vị trí lỗi, không giữ nội dung hay ai đã gọi.
const KEEP = 200; // số lần gần nhất dùng để tính p95
const MAX_ERRORS = 20;
/** Cố ý giữ kết nối chờ thay đổi nên không tính là chậm. */
const WAITING = 'GET /household/changes';

let startedAt, routes, errors;
export function resetMetrics() {
  startedAt = Date.now();
  routes = new Map();
  errors = [];
}
resetMetrics();

const nameOf = (req) => (req.route ? `${req.method} ${req.route.path}` : null);

export function measure(req, res, next) {
  const from = performance.now();
  res.on('finish', () => {
    const name = nameOf(req);
    if (!name || name === WAITING) return;
    const ms = performance.now() - from;
    if (!routes.has(name)) routes.set(name, { count: 0, total: 0, max: 0, failed: 0, recent: [] });
    const r = routes.get(name);
    r.count++;
    r.total += ms;
    r.max = Math.max(r.max, ms);
    if (res.statusCode >= 500) r.failed++;
    r.recent.push(ms);
    if (r.recent.length > KEEP) r.recent.shift();
  });
  next();
}

/** Không ghi thông điệp lỗi: trong đó có thể có dữ liệu người dùng. Chi tiết đầy đủ vẫn nằm ở cửa sổ máy chủ. */
export function noteError(err, req) {
  const where = /[\\/]src[\\/]([^\s:)]+:\d+)/.exec(err?.stack ?? '')?.[1]?.replaceAll('\\', '/') ?? null;
  errors.unshift({ at: new Date(), route: nameOf(req) ?? req.method, kind: [err?.name ?? 'Error', err?.code].filter(Boolean).join(' '), where });
  errors.length = Math.min(errors.length, MAX_ERRORS);
}

const round = (ms) => Math.round(ms * 10) / 10;
export function p95(values) {
  const sorted = [...values].sort((a, b) => a - b);
  return sorted.length ? sorted[Math.ceil(sorted.length * 0.95) - 1] : 0;
}

export function report() {
  const rows = [...routes].map(([route, r]) => ({ route, count: r.count, average: round(r.total / r.count), p95: round(p95(r.recent)), max: round(r.max), failed: r.failed, total: r.total }));
  const sum = (key) => rows.reduce((n, r) => n + r[key], 0), count = sum('count');
  return {
    startedAt: new Date(startedAt),
    count,
    failed: sum('failed'),
    average: count ? round(sum('total') / count) : 0,
    p95: round(p95([...routes.values()].flatMap((r) => r.recent))),
    // Tốn nhiều thời gian nhất cộng lại thì đáng tối ưu trước.
    routes: rows.sort((a, b) => b.total - a.total).slice(0, 15).map(({ total, ...r }) => r),
    errors,
  };
}
