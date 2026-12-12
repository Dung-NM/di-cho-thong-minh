// "Hôm nay nấu gì": hỏi AI, kiểm tra từng món, thiếu thì thêm món xếp theo luật. Chỉ đề xuất, không ghi gì vào dữ liệu của nhà.
import { fail } from '../lib/errors.js';
import { readInt } from '../lib/input.js';
import { Limiter } from '../lib/limiter.js';
import { conflictsOf } from '../rules/diets.js';
import { daysBetween, today, usableOn } from '../rules/expiry.js';
import { checkIdeas, FINAL, foodsWanted, isHot, pickIdeas, unitsOf, wantsHot } from '../rules/ideas.js';
import { lotsOf, rankRecipes } from '../rules/suggest.js';
import { propose, ready, realDishes } from './ai.js';
import { groupedFoods, readEaters } from './eating.js';
import { cookable, kitchenOf } from './suggest.js';

const MOST = 5;
/** Cố có chừng này món chưa có trong công thức của nhà, miễn là món có thật. */
const MIN_NEW = 2;
/** Hỏi thừa vài món để sau khi loại vẫn đủ. */
const ASK = 8, ASK_NEW = 4;
/** Lượt đầu đã lâu hơn chừng này thì không hỏi thêm, để app khỏi chờ quá lâu. */
const RETRY_WITHIN_MS = 45_000;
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

/** Phần riêng của lần hỏi. Không có tên người, email hay tên nhà. `more` chỉ có khi hỏi thêm: các món không lấy nữa và các món viết sai cần sửa. */
export function askText({ stock, eaters, foods, units, servings, wish, on, warnDays, more }) {
  const left = (s) => {
    if (!s.expiresOn) return '';
    const days = daysBetween(on, s.expiresOn);
    return days <= warnDays ? ` (SẮP HẾT HẠN, còn ${days} ngày)` : ` (còn ${days} ngày)`;
  };
  const avoid = [...new Set(eaters.flatMap((e) => [...e.allergies.map((a) => `dị ứng ${GROUPS[a]}`), ...(e.diet ? [DIETS[e.diet]] : []), ...e.avoid.map((id) => `không ăn ${foods.get(id)?.name}`)]))];
  const taste = eaters.map((e) => e.taste).filter(Boolean), wanted = foodsWanted(wish, foods);
  return [
    more ? `Nấu cho ${servings} người. Đề xuất tối đa ${ASK_NEW} món, tất cả là món mới có thật, không trùng: ${more.skip.join(', ')}.${more.fix.length ? ` Những món này viết sai, vẫn hợp thì viết lại cho đúng: ${more.fix.map((r) => `${r.name} (${r.reason})`).join('; ')}.` : ''}` : `Nấu cho ${servings} người. Đề xuất tối đa ${ASK} món, trong đó khoảng ${ASK_NEW} món mới có thật.`,
    ...(wish ? ['', `Gia đình muốn: ${JSON.stringify(wish)}`] : []),
    ...(wanted.length ? [`Món nào cũng phải dùng: ${wanted.map((f) => `${f.name} [${f.id}]${stock.some((s) => s.foodId === f.id) ? '' : ' (chưa có trong tủ, nhà sẽ mua)'}`).join(' hoặc ')}. Nghĩ tới những món người Việt vẫn làm từ thứ đó, kể cả chè, gỏi, sinh tố, bánh; đừng cố nhét thêm đồ trong tủ vào món vốn không có.`] : []),
    '', 'Trong tủ có:', ...(stock.length ? stock.map((s) => `- ${foods.get(s.foodId).name} [${s.foodId}]: ${s.quantity} ${units.get(s.unitId).name}${left(s)}`) : ['- chưa ghi món nào']),
    '', 'Phải tránh:', ...(avoid.length ? avoid.map((a) => `- ${a}`) : ['- không có gì']),
    ...(taste.length ? ['', 'Ý thích của người ăn:', ...taste.map((t) => `- ${JSON.stringify(t)}`)] : []),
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
  const started = Date.now(), wanted = foodsWanted(wish, kitchen.foods).map((f) => f.id);
  // Công thức chắc chắn không đúng ý thì khỏi đưa cho AI, để nó khỏi phí chỗ.
  const fitting = recipes.filter((r) => (!wanted.length || r.ingredients.some((i) => wanted.includes(i.foodId))) && (!wantsHot(wish) || isHot(r, kitchen.foods)));
  const catalog = useAi ? catalogText(kitchen, fitting) : '';
  const nameOf = (k) => k.dish?.name ?? recipes.find((r) => r.id === k.recipeId).name;
  /** Hỏi một lượt: chỉ giữ món qua được luật và, nếu là món mới, là món có thật. Không soát được thì bỏ món mới. */
  const round = async (before, more) => {
    const list = await propose({ catalog, ask: askText({ ...args, more }) });
    if (!list) return null;
    const { kept, rejected } = checkIdeas(list, { wish, servings, foods: kitchen.foods, units: kitchen.units, eaters, recipes, lots: lotsOf(usable, kitchen), kitchen, on, seen: before.map(nameOf) });
    const fresh = kept.filter((k) => k.dish);
    const real = fresh.length ? await realDishes(fresh.map((k) => ({ name: k.dish.name, foods: k.dish.ingredients.map((i) => kitchen.foods.get(i.foodId).name) }))) : new Set();
    const fake = new Set(fresh.filter((_, i) => !real?.has(i)));
    return { list, judged: Boolean(real), kept: kept.filter((k) => !fake.has(k)), rejected: [...rejected, ...[...fake].map((k) => ({ name: k.dish.name, isDish: true, reason: real ? 'không phải món có thật' : 'chưa soát được có phải món có thật không' }))] };
  };
  let raw = null, all = [], rejected = [];
  if (useAi) {
    const first = await round([]);
    if (first) ({ list: raw, kept: all, rejected } = first);
    // Hỏi thêm đúng một lần khi chưa có món nào đúng ý, hoặc nhà không nói muốn gì mà thiếu món mới. Có một món chuẩn đúng ý là đủ, không ép thêm kẻo AI bịa.
    const short = wish ? !all.length : all.filter((k) => k.dish).length < MIN_NEW;
    if (first?.judged && short && Date.now() - started < RETRY_WITHIN_MS) {
      const dishes = rejected.filter((r) => r.isDish), fix = dishes.filter((r) => !FINAL.has(r.reason));
      const again = await round(all, { skip: [...all.map(nameOf), ...dishes.filter((r) => !fix.includes(r)).map((r) => r.name)], fix });
      if (again) [raw, all, rejected] = [[...raw, ...again.list], [...all, ...again.kept], [...rejected, ...again.rejected]];
    }
    if (first && !first.judged && !all.length) raw = null; // coi như AI chưa trả lời được
  }
  const kept = pickIdeas(all, MOST, MIN_NEW);
  // Nhà đã nói muốn ăn gì thì thà ít món còn hơn thêm món xếp theo luật, vì luật không hiểu câu đó.
  if (wish && kept.length) return { raw, rejected, ideas: kept };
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
  return { by: out.raw && out.ideas.some((i) => i.why) ? 'ai' : 'rules', reason: !ready() ? 'off' : !useAi ? 'limit' : !out.raw ? 'failed' : wish && !out.ideas.some((i) => i.why) ? 'nomatch' : null, ideas: out.ideas };
}

export const resetIdeaLimit = () => limit.clear();
