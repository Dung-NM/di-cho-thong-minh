// Gợi ý món từ đồ trong tủ, và xếp thực đơn nhiều ngày. Hàm thuần, chấm điểm theo luật cố định nên cùng dữ liệu luôn ra cùng kết quả.
//
// kitchen = { foods: Map id -> { conversions, categoryId, spice }, units: Map id -> { id, kind, factor } }
// stock   = [{ foodId, quantity, unitId, expiresOn }]
// recipe  = { id, name, kind, servings, ingredients: [{ foodId, quantity, unitId }] }
import { daysBetween, usableOn } from './expiry.js';
import { baseOf } from './units.js';

/** Đủ 99,9% là đủ: app và máy chủ làm tròn nhiều lần nên có thể lệch rất nhỏ. */
const ENOUGH = 0.999;

/** Tủ dưới dạng các lần cất, theo đơn vị gốc, hết hạn trước đứng trước. */
export const lotsOf = (stock, { foods, units }) =>
  stock
    .filter((s) => foods.has(s.foodId))
    .map((s) => {
      const { base, factor } = baseOf(units.get(s.unitId), foods.get(s.foodId).conversions);
      return { foodId: s.foodId, base, left: s.quantity * factor, expiresOn: s.expiresOn };
    })
    .sort((a, b) => (a.expiresOn ?? '9999').localeCompare(b.expiresOn ?? '9999'));

/** Từng nguyên liệu lấy được bao nhiêu phần từ tủ vào ngày `on`. `take` thì trừ luôn khỏi `lots`. */
export function cover(recipe, servings, lots, { foods, units }, on, take = false) {
  return recipe.ingredients.map((i) => {
    const { base, factor } = baseOf(units.get(i.unitId), foods.get(i.foodId).conversions);
    const need = (i.quantity * servings * factor) / recipe.servings;
    let left = need, soonest = null;
    for (const l of lots) {
      if (l.foodId !== i.foodId || l.base !== base || l.left <= 0 || !usableOn(l.expiresOn, on)) continue;
      if (left <= need * 1e-6) break;
      const taken = Math.min(left, l.left);
      left -= taken;
      soonest ??= l.expiresOn;
      if (take) l.left -= taken;
    }
    return { foodId: i.foodId, spice: foods.get(i.foodId).spice, share: 1 - left / need, soonest };
  });
}

/**
 * Xếp các công thức theo tủ của nhà: đủ đồ nấu ngay đứng trước, rồi tới món dùng được nhiều đồ sắp hết hạn, rồi tới món nhà có sẵn nhiều nguyên liệu.
 * Món mà nhà không có gì ngoài gia vị thì không gợi ý. `missing` là đồ thiếu, `spices` là gia vị tủ không ghi đủ.
 */
export function rankRecipes({ recipes, stock, kitchen, servings, on, warnDays }) {
  const lots = lotsOf(stock, kitchen);
  return recipes
    .map((r) => {
      const all = cover(r, servings, lots, kitchen, on), main = all.filter((c) => !c.spice);
      const short = (list) => list.filter((c) => c.share < ENOUGH).map((c) => c.foodId);
      return {
        recipeId: r.id,
        name: r.name,
        missing: short(main),
        spices: short(all.filter((c) => c.spice)),
        expiring: main.filter((c) => c.soonest && daysBetween(on, c.soonest) <= warnDays).map((c) => c.foodId),
        share: main.length ? main.reduce((n, c) => n + c.share, 0) / main.length : 0,
      };
    })
    .filter((r) => r.share > 0)
    .sort((a, b) => (b.missing.length === 0) - (a.missing.length === 0) || b.expiring.length - a.expiring.length || b.share - a.share || a.missing.length - b.missing.length || a.name.localeCompare(b.name, 'vi') || a.recipeId - b.recipeId)
    .map(({ recipeId, missing, spices, expiring }) => ({ recipeId, missing, spices, expiring }));
}

/** Một bữa có mấy món thì gồm những loại nào; không có đúng loại thì lấy loại đứng sau trong ngoặc. */
const PLATES = {
  breakfast: [['light', 'onebowl', 'main']],
  1: [['main', 'onebowl']],
  2: [['main'], ['vegetable', 'soup']],
  3: [['main'], ['vegetable'], ['soup', 'vegetable']],
};
const platesOf = (meal, dishes) => (meal === 'breakfast' ? PLATES.breakfast : PLATES[dishes]);
export const kindOf = (recipe) => recipe.kind ?? 'main';

const ALTERNATIVES = 6;

/**
 * Xếp món cho các bữa còn trống, lần lượt theo ngày, mỗi món xếp xong thì coi như đã dùng đồ trong tủ.
 * slots: [{ date, meal }] theo thứ tự thời gian; planned: các bữa đã xếp mà chưa nấu, dùng đồ trước.
 * Trả về [{ date, meal, recipeId, others }], others là các món thay thế theo thứ tự hợp dần.
 */
export function buildMenu({ recipes, stock, kitchen, servings, slots, dishes, planned = [], recent = new Set(), favourites = new Set(), warnDays }) {
  const lots = lotsOf(stock, kitchen), byId = new Map(recipes.map((r) => [r.id, r]));
  for (const m of planned) if (m.recipe) cover(m.recipe, m.servings, lots, kitchen, m.date, true);
  const used = new Set(planned.map((m) => m.recipe?.id)), out = [];
  const mainFood = (r) => cover(r, servings, [], kitchen, slots[0].date).find((c) => !c.spice)?.foodId;
  let lastMain = null;

  for (const { date, meal } of slots) {
    for (const kinds of platesOf(meal, dishes)) {
      const score = (r) => {
        const main = cover(r, servings, lots, kitchen, date).filter((c) => !c.spice);
        const share = main.length ? main.reduce((n, c) => n + c.share, 0) / main.length : 0;
        const saved = main.filter((c) => c.share > 0 && c.soonest && daysBetween(date, c.soonest) <= warnDays).length;
        return share * 2 + saved - kinds.indexOf(kindOf(r)) * 0.5 + (favourites.has(r.id) ? 0.3 : 0) - (recent.has(r.id) ? 2 : 0)
          - (kindOf(r) === 'main' && mainFood(r) === lastMain ? 0.7 : 0);
      };
      const ranked = recipes
        .filter((r) => kinds.includes(kindOf(r)) && !used.has(r.id))
        .map((r) => ({ id: r.id, score: score(r) }))
        .sort((a, b) => b.score - a.score || a.id - b.id);
      if (!ranked.length) continue; // hết món khác nhau: để trống còn hơn lặp lại
      const [best, ...rest] = ranked, recipe = byId.get(best.id);
      used.add(best.id);
      if (kindOf(recipe) === 'main') lastMain = mainFood(recipe);
      cover(recipe, servings, lots, kitchen, date, true);
      out.push({ date, meal, recipeId: best.id, others: rest.slice(0, ALTERNATIVES).map((r) => r.id) });
    }
  }
  return out;
}
