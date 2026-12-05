// "Hôm nay nấu gì": hỏi AI, kiểm tra từng món, thiếu thì thêm món xếp theo luật. Chỉ đề xuất, không ghi gì vào dữ liệu của nhà.
import { fail } from '../lib/errors.js';
import { readInt } from '../lib/input.js';
import { Limiter } from '../lib/limiter.js';
import { conflictsOf } from '../rules/diets.js';
import { daysBetween, today, usableOn } from '../rules/expiry.js';
import { checkIdeas, unitsOf } from '../rules/ideas.js';
import { lotsOf, rankRecipes } from '../rules/suggest.js';
import { propose, ready } from './ai.js';
import { groupedFoods, readEaters } from './eating.js';
import { cookable, kitchenOf } from './suggest.js';

const MOST = 5;
/** Hỏi thừa vài món để sau khi loại vẫn đủ. */
const ASK = 7;
/** Mỗi lần gọi AI tốn tiền thật. */
const limit = new Limiter({ max: 20, windowMs: 60 * 60_000 });

const GROUPS = {
  fish: 'cá, nước mắm', shellfish: 'tôm, cua, mực, sò ốc, dầu hào', egg: 'trứng', milk: 'sữa, bơ, phô mai', soy: 'đậu nành, đậu phụ, nước tương', peanut: 'lạc', sesame: 'vừng', wheat: 'lúa mì, mì, nước tương',
};
const DIETS = {
  vegetarian: 'ăn chay: không thịt, cá, hải sản, nước mắm; được dùng trứng, sữa', vegan: 'ăn chay trường: không thịt, cá, hải sản, nước mắm, trứng, sữa', no_beef: 'không ăn thịt bò', no_pork: 'không ăn thịt heo',
};

/** Phần ít đổi: danh mục và công thức nhà này nấu được. */
export const catalogText = ({ foods, units }, recipes) => {
  const names = (food) => unitsOf(food, units).map((u) => `${u.id}=${u.name}`).join(', ');
  return [
    'DANH MỤC THỰC PHẨM (foodId | tên | đơn vị dùng được dạng unitId=tên)',
    ...[...foods.values()].filter((f) => !f.hidden).map((f) => `${f.id} | ${f.name}${f.spice ? ' (gia vị)' : ''} | ${names(f)}`),
    '', 'CÔNG THỨC CÓ SẴN (recipeId | tên | nguyên liệu)',
    ...recipes.map((r) => `${r.id} | ${r.name} | ${r.ingredients.map((i) => foods.get(i.foodId).name).join(', ')}`),
  ].join('\n');
};

/** Phần riêng của lần hỏi. Không có tên người, email hay tên nhà. */
export function askText({ stock, eaters, foods, units, servings, wish, on, warnDays }) {
  const left = (s) => {
    if (!s.expiresOn) return '';
    const days = daysBetween(on, s.expiresOn);
    return days <= warnDays ? ` (SẮP HẾT HẠN, còn ${days} ngày)` : ` (còn ${days} ngày)`;
  };
  const avoid = [...new Set(eaters.flatMap((e) => [...e.allergies.map((a) => `dị ứng ${GROUPS[a]}`), ...(e.diet ? [DIETS[e.diet]] : []), ...e.avoid.map((id) => `không ăn ${foods.get(id)?.name}`)]))];
  const taste = eaters.map((e) => e.taste).filter(Boolean);
  return [
    `Nấu cho ${servings} người. Đề xuất ${ASK} món.`,
    '', 'Trong tủ có:', ...(stock.length ? stock.map((s) => `- ${foods.get(s.foodId).name} [${s.foodId}]: ${s.quantity} ${units.get(s.unitId).name}${left(s)}`) : ['- chưa ghi món nào']),
    '', 'Phải tránh:', ...(avoid.length ? avoid.map((a) => `- ${a}`) : ['- không có gì']),
    ...(taste.length ? ['', 'Ý thích của người ăn:', ...taste.map((t) => `- ${JSON.stringify(t)}`)] : []),
    ...(wish ? ['', `Gia đình muốn: ${JSON.stringify(wish)}`] : []),
  ].join('\n');
}

/** Từ dữ liệu của nhà ra đầu vào của luật và của AI. Tách riêng để bộ đánh giá dùng lại. */
export function kitchenFor(view, eaters) {
  const kitchen = kitchenOf(view.catalog);
  kitchen.foods = groupedFoods({ ...view.catalog, foods: [...kitchen.foods.values()] });
  return { kitchen, recipes: cookable(view).filter((r) => !conflictsOf(r, eaters, kitchen.foods).length) };
}

export async function think({ kitchen, recipes, stock, eaters, servings, wish, on, warnDays, useAi }) {
  const usable = stock.filter((s) => usableOn(s.expiresOn, on)), args = { ...kitchen, stock: usable, eaters, servings, wish, on, warnDays };
  const raw = useAi ? await propose({ catalog: catalogText(kitchen, recipes), ask: askText(args) }) : null;
  const { kept, rejected } = raw ? checkIdeas(raw, { most: MOST, servings, foods: kitchen.foods, units: kitchen.units, eaters, recipes, lots: lotsOf(usable, kitchen), kitchen, on }) : { kept: [], rejected: [] };
  const byRules = rankRecipes({ recipes, stock: usable, kitchen, servings, on, warnDays }).filter((r) => !kept.some((k) => k.recipeId === r.recipeId)).slice(0, MOST - kept.length);
  return { raw, rejected, ideas: [...kept, ...byRules.map((r) => ({ recipeId: r.recipeId, dish: null, why: '' }))] };
}

/** `by` cho app biết món do ai chọn: 'ai', hoặc 'rules' khi AI chưa bật hay đang không trả lời. */
export async function ideas(household, body, view) {
  const servings = readInt(body, 'servings', 1, 100, 'Số người từ 1 đến 100');
  const wish = (typeof body?.wish === 'string' ? body.wish : '').normalize('NFC').replace(/\s+/g, ' ').trim();
  if ([...wish].length > 200) fail(400, 'invalid', 'Viết gọn trong 200 ký tự nhé', 'wish');
  const eaters = readEaters(body, view.eating), useAi = ready() && !limit.waitSeconds(household.id);
  if (useAi) limit.hit(household.id);
  const out = await think({ ...kitchenFor(view, eaters), stock: view.items, eaters, servings, wish, on: today(), warnDays: household.warn_days, useAi });
  return { by: out.raw && out.ideas.some((i) => i.why) ? 'ai' : 'rules', reason: !ready() ? 'off' : !useAi ? 'limit' : out.raw ? null : 'failed', ideas: out.ideas };
}

export const resetIdeaLimit = () => limit.clear();
