// Kiểm tra món do AI đề xuất trước khi cho người dùng thấy: chỉ thực phẩm có thật trong danh mục, lượng hợp lý, đúng điều phải tránh.
import { conflictsOf, groupsIn } from './diets.js';
import { cover } from './suggest.js';
import { baseOf } from './units.js';

const KINDS = ['main', 'vegetable', 'soup', 'onebowl', 'light'];
/** Nhiều hơn chừng này cho một người trong một món thì chắc là nhầm đơn vị. */
const MOST = { mass: 1000, volume: 1000, count: 6 };
const clean = (s) => (typeof s === 'string' ? s : '').normalize('NFC').replace(/\s+/g, ' ').trim();
const key = (name) => clean(name).toLowerCase();

/** Món mới hợp lệ thì trả về công thức, không thì trả về lý do bị loại. */
export function checkDish(dish, { servings, foods, units, eaters }) {
  const name = clean(dish?.name), steps = (Array.isArray(dish?.steps) ? dish.steps : []).map(clean).filter(Boolean);
  if (!name || [...name].length > 100) return { reason: 'tên món không hợp lệ' };
  if (!steps.length || steps.length > 15 || steps.some((s) => [...s].length > 500)) return { reason: 'cách nấu không hợp lệ' };
  const lines = Array.isArray(dish.ingredients) ? dish.ingredients : [];
  if (!lines.length || lines.length > 25) return { reason: 'không có nguyên liệu' };
  const ingredients = [];
  for (const line of lines) {
    const food = foods.get(line?.foodId), unit = units.get(line?.unitId);
    if (!food || food.hidden) return { reason: 'dùng thực phẩm không có trong danh mục' };
    if (ingredients.some((i) => i.foodId === food.id)) return { reason: 'ghi trùng nguyên liệu' };
    if (!unit || unit.hidden) return { reason: 'đơn vị không có' };
    if (!unitsOf(food, units).some((u) => u.id === unit.id)) return { reason: `đơn vị không hợp với ${food.name}` };
    const quantity = Math.round(Number(line.quantity) * 1000) / 1000;
    const { base, factor } = baseOf(unit, food.conversions);
    if (!(quantity > 0) || quantity * factor > (MOST[base] ?? MOST.count) * servings) return { reason: `lượng ${food.name} không hợp lý` };
    ingredients.push({ foodId: food.id, quantity, unitId: unit.id });
  }
  const recipe = { name, kind: KINDS.includes(dish.kind) ? dish.kind : 'main', servings, steps: steps.join('\n'), ingredients };
  // Tên món hay cách nấu nhắc tới thịt, tôm, trứng... mà phần nguyên liệu không có là món bịa. Gia vị thì được nhắc mà không cần ghi lượng.
  const listed = new Set(ingredients.flatMap((i) => [...foods.get(i.foodId).groups]));
  const spices = [...foods.values()].filter((f) => f.spice && !f.hidden).map((f) => f.name.toLowerCase());
  const text = spices.reduce((t, s) => t.replaceAll(s, ' '), `${name}\n${recipe.steps}`.toLowerCase());
  const extra = [...groupsIn(text)].find((g) => !listed.has(g));
  if (extra) return { reason: 'cách nấu nhắc tới thứ không có trong nguyên liệu' };
  if (conflictsOf(recipe, eaters, foods).length) return { reason: 'có thứ phải tránh' };
  return { recipe };
}

/** Những đơn vị ghi được cho một thực phẩm: cùng kiểu với đơn vị thường dùng, hoặc có hệ số quy đổi. */
export function unitsOf(food, units) {
  const bases = new Set([food.unitId, ...food.conversions.map((c) => c.unitId)].map((id) => baseOf(units.get(id), food.conversions).base));
  return [...units.values()].filter((u) => !u.hidden && bases.has(baseOf(u, food.conversions).base));
}

/**
 * Lọc các đề xuất: bỏ món sai, món trùng, món không dùng gì trong tủ. Món mới trùng tên với công thức đã có thì dùng luôn công thức đó.
 * recipes là các công thức nhà này nấu được và không trái điều phải tránh.
 */
export function checkIdeas(ideas, { most, servings, foods, units, eaters, recipes, lots, kitchen, on }) {
  const byId = new Map(recipes.map((r) => [r.id, r])), byName = new Map(recipes.map((r) => [key(r.name), r]));
  const kept = [], rejected = [], seen = new Set();
  for (const idea of ideas) {
    const drop = (reason) => rejected.push({ name: clean(idea?.dish?.name) || `công thức ${idea?.recipeId}`, reason });
    const why = [...clean(idea?.why)].slice(0, 200).join('');
    let recipe = idea?.recipeId != null ? byId.get(idea.recipeId) : byName.get(key(idea?.dish?.name)), isNew = false;
    if (!recipe && idea?.recipeId != null) { drop('không có công thức này, hoặc có thứ phải tránh'); continue; }
    if (!recipe) {
      const checked = checkDish(idea?.dish, { servings, foods, units, eaters });
      if (checked.reason) { drop(checked.reason); continue; }
      recipe = checked.recipe;
      isNew = true;
    }
    if (seen.has(key(recipe.name))) { drop('trùng món'); continue; }
    if (lots.length && !cover(recipe, servings, lots, kitchen, on).some((c) => !c.spice && c.share > 0)) { drop('không dùng gì trong tủ'); continue; }
    seen.add(key(recipe.name));
    if (kept.length < most) kept.push(isNew ? { recipeId: null, dish: recipe, why } : { recipeId: recipe.id, dish: null, why });
  }
  return { kept, rejected };
}
