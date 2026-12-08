// Báo ngay cho các máy đang mở khi dữ liệu của nhà vừa đổi.
//
// App hỏi "có gì mới hơn `since` không", máy chủ giữ câu hỏi lại tới khi có thay đổi hoặc hết giờ.
// Số đếm nằm trong bộ nhớ nên chỉ đúng khi chạy một máy chủ. Khởi động lại thì `start` đổi, app thấy khác và tự lấy lại.
const start = Date.now().toString(36);
const homes = new Map(); // mã nhà -> { n, waiting: Set<hàm gọi khi có thay đổi> }

const homeOf = (id) => {
  if (!homes.has(id)) homes.set(id, { n: 0, waiting: new Set() });
  return homes.get(id);
};

export const revOf = (householdId) => `${start}-${homeOf(householdId).n}`;

export function changed(householdId) {
  const home = homeOf(householdId);
  home.n++;
  for (const wake of [...home.waiting]) wake();
}

/** Danh mục chung đổi thì nhà nào cũng thấy khác. */
export const changedForAll = () => [...homes.keys()].forEach(changed);

/** Trả về ngay nếu đã khác `since`, không thì chờ tối đa `ms`. `signal` ngắt khi app đóng kết nối. */
export async function waitForChange(householdId, since, ms, signal) {
  const home = homeOf(householdId);
  if (revOf(householdId) === since && !signal?.aborted) {
    await new Promise((resolve) => {
      const done = () => {
        clearTimeout(timer);
        home.waiting.delete(done);
        signal?.removeEventListener('abort', done);
        resolve();
      };
      const timer = setTimeout(done, ms);
      home.waiting.add(done);
      signal?.addEventListener('abort', done);
    });
  }
  return { rev: revOf(householdId) };
}

export const waitingCount = (householdId) => homeOf(householdId).waiting.size;
