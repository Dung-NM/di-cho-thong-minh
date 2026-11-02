// Quy đổi đơn vị (BR-02). Hàm thuần, không đụng cơ sở dữ liệu.
//
// unit:        { id, kind: 'mass' | 'volume' | 'count', factor }
// conversions: quy đổi riêng của món, [{ unitId, kind, factor }]; 1 củ hành tây = 150 g

export const round3 = (n) => Math.round((n + Number.EPSILON) * 1000) / 1000;

/**
 * Đưa về đơn vị gốc: g cho khối lượng, ml cho thể tích, chính đơn vị đó nếu không quy đổi được.
 * Hai lượng cùng món cộng trừ được với nhau khi và chỉ khi có cùng `base`.
 */
export function toBase(quantity, unit, conversions = []) {
  if (!(quantity > 0)) throw new RangeError('Số lượng phải lớn hơn 0'); // BR-01
  if (unit.kind !== 'count') return { quantity: round3(quantity * unit.factor), base: unit.kind };
  const own = conversions.find((c) => c.unitId === unit.id);
  if (own) return { quantity: round3(quantity * own.factor), base: own.kind };
  return { quantity: round3(quantity), base: `unit:${unit.id}` };
}

/**
 * Gộp các dòng cùng món quy đổi được, giữ riêng các dòng không quy đổi được.
 * lines: [{ foodId, quantity, unit, conversions }] -> [{ foodId, quantity, base }]
 */
export function mergeLines(lines) {
  const out = new Map();
  for (const l of lines) {
    const { quantity, base } = toBase(l.quantity, l.unit, l.conversions);
    const key = `${l.foodId}|${base}`;
    const row = out.get(key) ?? { foodId: l.foodId, quantity: 0, base };
    row.quantity = round3(row.quantity + quantity);
    out.set(key, row);
  }
  return [...out.values()];
}
