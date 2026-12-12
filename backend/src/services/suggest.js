// Gợi ý món nấu từ tủ và thực đơn nhiều ngày. Chỉ đề xuất; bữa ăn chỉ được tạo khi người dùng xem lại và bấm lưu.
import { query, tx } from '../db/index.js';
import { fail } from '../lib/errors.js';
import { readDate, readInt, readKey } from '../lib/input.js';
import { addDays, today } from '../rules/expiry.js';
import { buildMenu, rankRecipes } from '../rules/suggest.js';
import { conflictsOf } from '../rules/diets.js';
import { eatersOf, groupedFoods, readEaters } from './eating.js';
import { MEALS, addDish } from './meals.js';
import { once } from './once.js';

const USUAL_SERVINGS = 4;
const MAX_DAYS = 7;
/** Món đã nấu trong chừng này ngày thì xếp sau, để đỡ ăn lặp. */
const RECENT_DAYS = 10;

/** Danh mục dạng tra nhanh cho các luật; gia vị là món không cần theo dõi hạn (BR-10). */
export function kitchenOf({ units, categories, foods }) {
  const needs = new Map(categories.map((c) => [c.id, c.needsExpiry]));
  return {
    units: new Map(units.map((u) => [u.id, u])),
    foods: new Map(foods.map((f) => [f.id, { ...f, spice: !needs.get(f.categoryId) || f.own?.needsExpiry === false }])),
  };
}

/** Số người của lần xếp bữa gần nhất. */
export const usualServings = (meals) => (meals.length ? meals.reduce((a, b) => (a.id > b.id ? a : b)).servings : USUAL_SERVINGS);

/** Công thức nhà này nấu được. */
export const cookable = ({ recipes, library }) => [...recipes, ...library].filter((r) => !r.hidden);

/** Gợi ý theo dữ liệu vừa gửi cho app, để app luôn thấy gợi ý khớp với tủ. Món có người dị ứng thì không gợi ý. */
export const suggestions = (household, { catalog, items, recipes, library, meals, conflicts }) =>
  rankRecipes({
    recipes: cookable({ recipes, library }).filter((r) => !conflicts.some((c) => c.recipeId === r.id && c.kind === 'allergy')),
    stock: items,
    kitchen: kitchenOf(catalog),
    servings: usualServings(meals),
    on: today(),
    warnDays: household.warn_days,
  });

function readMenu(body) {
  const startsOn = readDate(body, 'startsOn', 'Ngày chưa đúng');
  if (startsOn < today() || startsOn > addDays(today(), 60)) fail(400, 'invalid', 'Chọn từ hôm nay trở đi', 'startsOn');
  const meals = [...new Set(Array.isArray(body?.meals) ? body.meals : [])];
  if (!meals.length || meals.some((m) => !Object.hasOwn(MEALS, m))) fail(400, 'invalid', 'Chọn ít nhất một bữa', 'meals');
  return {
    startsOn,
    days: readInt(body, 'days', 1, MAX_DAYS, `Chọn từ 1 đến ${MAX_DAYS} ngày`),
    meals: Object.keys(MEALS).filter((m) => meals.includes(m)),
    dishes: readInt(body, 'dishes', 1, 3, 'Mỗi bữa từ 1 đến 3 món'),
    servings: readInt(body, 'servings', 1, 100, 'Số người từ 1 đến 100'),
  };
}

/** Những bữa còn trống trong khoảng ngày, và những gì luật cần để xếp. */
export async function menuInput(household, body, view) {
  const want = readMenu(body), endsOn = addDays(want.startsOn, want.days - 1);
  const eaters = readEaters(body, await eatersOf(household)), foods = groupedFoods(view.catalog);
  const recipes = cookable(view).filter((r) => !conflictsOf(r, eaters, foods).length), byId = new Map([...view.recipes, ...view.library].map((r) => [r.id, r]));
  const taken = new Set(view.meals.map((m) => `${m.date}|${m.meal}`));
  const slots = [];
  for (let i = 0; i < want.days; i++) for (const meal of want.meals) if (!taken.has(`${addDays(want.startsOn, i)}|${meal}`)) slots.push({ date: addDays(want.startsOn, i), meal });
  const cooked = await query('SELECT DISTINCT recipe_id AS id FROM cooked WHERE household_id = $1 AND cooked_on >= $2 AND recipe_id IS NOT NULL', [household.id, addDays(today(), -RECENT_DAYS)]);
  return {
    ...want,
    slots,
    recipes,
    stock: view.items,
    kitchen: kitchenOf(view.catalog),
    planned: view.meals.filter((m) => !m.cooked && m.date >= today() && m.date <= endsOn).map((m) => ({ ...m, recipe: byId.get(m.recipeId) })).sort((a, b) => a.date.localeCompare(b.date) || a.id - b.id),
    recent: new Set(cooked.map((r) => r.id)),
    favourites: new Set(view.favourites),
    warnDays: household.warn_days,
  };
}

export async function menu(household, body, view) {
  const input = await menuInput(household, body, view);
  return { full: input.slots.length === 0, dishes: input.slots.length ? buildMenu(input) : [] };
}

/** Lưu các món người dùng giữ lại. Món đã có đúng bữa đó rồi thì bỏ qua. Trả về số món đã xếp. */
export async function saveMenu(household, body) {
  const key = readKey(body, 'requestId');
  const rows = Array.isArray(body?.items) ? body.items : [];
  if (!rows.length) fail(400, 'invalid', 'Chọn ít nhất một món', 'items');
  if (rows.length > MAX_DAYS * 9) fail(400, 'invalid', 'Nhiều món quá, bạn chọn ít ngày hơn nhé', 'items');
  return tx(() => once(household, key, async () => {
    let added = 0;
    for (const row of rows) added += await addDish(household, { ...row, servings: body.servings });
    return added;
  }));
}
