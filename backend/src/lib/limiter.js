/** Đếm số lần trong một khoảng thời gian, giữ trong bộ nhớ. Khởi động lại máy chủ thì đếm lại từ đầu. */
export class Limiter {
  #hits = new Map();

  constructor({ max, windowMs }) {
    this.max = max;
    this.windowMs = windowMs;
  }

  #recent(key) {
    const since = Date.now() - this.windowMs;
    return (this.#hits.get(key) ?? []).filter((t) => t > since);
  }

  /** Số giây còn phải chờ; 0 là được phép. */
  waitSeconds(key) {
    const recent = this.#recent(key);
    if (recent.length < this.max) return 0;
    return Math.max(1, Math.ceil((recent[recent.length - this.max] + this.windowMs - Date.now()) / 1000));
  }

  hit(key) {
    if (this.#hits.size > 10_000) this.#sweep();
    this.#hits.set(key, [...this.#recent(key), Date.now()].slice(-this.max));
  }

  clear(key) {
    if (key === undefined) this.#hits.clear();
    else this.#hits.delete(key);
  }

  #sweep() {
    for (const key of this.#hits.keys()) if (!this.#recent(key).length) this.#hits.delete(key);
  }
}
