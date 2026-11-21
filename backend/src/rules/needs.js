// Tính đồ cần mua từ kế hoạch (FR-12, BR-02, BR-03, BR-05). Hàm thuần, không đụng cơ sở dữ liệu.
import { usableOn } from './expiry.js';
import { baseOf, round3 } from './units.js';

const EPS = 1e-6; // bù sai số khi chia khẩu phần: ba lần 1/3 quả là 1 quả, không phải 2
const up = (n) => Math.ceil(n - EPS);

/** Lượng phải mua: g và ml làm tròn lên hết số, đồ đếm được thì mua cả củ, cả hộp. */
const toBuy = (quantity, unit, factor) => (unit.kind === 'count' ? up(quantity / factor) : round3(up(quantity) / factor));

/** Lượng chỉ để đọc. `down` là làm tròn xuống, để không nói quá số đang có. */
function shown(quantity, unit, factor, down = false) {
  const n = unit.kind === 'count' ? quantity / factor : quantity;
  const scale = unit.kind === 'count' ? 100 : n >= 10 ? 1 : 10;
  const tidy = (down ? Math.floor(n * scale + EPS) : Math.max(1, Math.round(n * scale))) / scale;
  return unit.kind === 'count' ? tidy : round3(tidy / factor);
}

/**
 * lines: [{ day, foodId, quantity, unitId }] — lượng đã nhân theo số người, mỗi nguyên liệu của mỗi bữa một dòng
 * stock: [{ foodId, quantity, unitId, expiresOn }]
 * foods: Map id -> { unitId, conversions }, units: Map id -> { id, kind, factor }
 *
 * Trả về mỗi thực phẩm một dòng cho mỗi nhóm đơn vị quy đổi được với nhau:
 *   need   cần cho mọi bữa        have  phần tủ góp được, còn hạn vào đúng ngày nấu
 *   buy    phải mua thêm, 0 là đủ  full  mua đủ mà không trông vào tủ
 *   stock  còn dùng được trong tủ  late  có trong tủ nhưng hết hạn trước ngày nấu
 *   other  có trong tủ theo đơn vị không đổi được sang đơn vị của dòng này
 *   check  người dùng nên xem lại vì khác đơn vị
 */
export function planNeeds({ lines, stock, foods, units }) {
  const groups = new Map();
  for (const l of [...lines].sort((a, b) => (a.day < b.day ? -1 : a.day > b.day ? 1 : 0))) {
    const { base, factor } = baseOf(units.get(l.unitId), foods.get(l.foodId).conversions);
    const key = `${l.foodId}|${base}`;
    if (!groups.has(key)) groups.set(key, { foodId: l.foodId, base, unitId: l.unitId, need: 0, have: 0, first: l.day, uses: [] });
    const g = groups.get(key);
    g.need += l.quantity * factor;
    g.uses.push({ day: l.day, quantity: l.quantity * factor });
  }

  const wanted = new Set([...groups.values()].map((g) => g.foodId));
  const lots = stock.filter((s) => wanted.has(s.foodId)).map((s) => {
    const { base, factor } = baseOf(units.get(s.unitId), foods.get(s.foodId).conversions);
    return { ...s, base, left: s.quantity * factor, late: false };
  }).sort((a, b) => (a.expiresOn ?? '9999').localeCompare(b.expiresOn ?? '9999')); // đồ hết hạn trước dùng trước

  const perFood = new Map();
  for (const g of groups.values()) perFood.set(g.foodId, (perFood.get(g.foodId) ?? 0) + 1);

  return [...groups.values()].map((g) => {
    const mine = lots.filter((s) => s.foodId === g.foodId && s.base === g.base);
    const start = mine.filter((s) => usableOn(s.expiresOn, g.first)).reduce((n, s) => n + s.left, 0);
    for (const use of g.uses) {
      let short = use.quantity;
      for (const s of mine) {
        if (!usableOn(s.expiresOn, use.day)) continue;
        const taken = Math.min(short, s.left);
        s.left -= taken;
        short -= taken;
        g.have += taken;
      }
      if (short > EPS) for (const s of mine) if (s.left > EPS && !usableOn(s.expiresOn, use.day)) s.late = true;
    }
    // Ghi theo đơn vị hay dùng của món; không đổi sang được thì theo đơn vị trong công thức.
    const food = foods.get(g.foodId), usual = units.get(food.unitId);
    const unit = baseOf(usual, food.conversions).base === g.base ? usual : units.get(g.unitId);
    const { factor } = baseOf(unit, food.conversions);
    const short = g.need - g.have, buy = short > EPS ? toBuy(short, unit, factor) : 0;
    const late = mine.filter((s) => s.late).reduce((n, s) => n + s.left, 0);
    // Nhóm đơn vị kia có dòng riêng thì đồ của nó đã được tính ở dòng đó.
    const other = lots.filter((s) => s.foodId === g.foodId && !groups.has(`${s.foodId}|${s.base}`) && usableOn(s.expiresOn, g.first));
    return {
      foodId: g.foodId,
      unitId: unit.id,
      need: shown(g.need, unit, factor),
      have: g.have > EPS ? shown(g.have, unit, factor, true) : 0,
      buy,
      full: toBuy(g.need, unit, factor),
      stock: start > EPS ? shown(start, unit, factor, true) : 0,
      late: late > EPS ? shown(late, unit, factor, true) : 0,
      other: other.map((s) => ({ quantity: s.quantity, unitId: s.unitId })),
      check: perFood.get(g.foodId) > 1 || (buy > 0 && other.length > 0),
    };
  });
}
