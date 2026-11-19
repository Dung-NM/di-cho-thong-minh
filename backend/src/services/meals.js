// Công thức và kế hoạch bữa ăn (FR-10, FR-11). Không việc nào ở đây đụng tới tủ lạnh hay danh sách mua.
import { one, query, tx } from '../db/index.js';
import { fail } from '../lib/errors.js';
import { readChoice, readDate, readId, readInt, readKey, readQuantity, readText } from '../lib/input.js';
import { addDays, today } from '../rules/expiry.js';
import { readFood, readUnit } from './fridge.js';
import { once } from './once.js';

const MAX_RECIPES = 300;
const MAX_INGREDIENTS = 50;
const MAX_STEPS = 5000;
/** App cho xem lại 8 tuần; thêm một ngày vì điện thoại có thể chưa sang ngày mới. */
const DAYS_BACK = 57;
const DAYS_AHEAD = 366;
/** App cho hoàn tác trong 10 giây; máy chủ chờ lâu hơn để mạng chậm vẫn kịp. */
const UNDO_WINDOW = '2 minutes';

const MEALS = { breakfast: 'sáng', lunch: 'trưa', dinner: 'tối' };

export const allRecipes = (household) =>
  query(
    `SELECT r.id, r.name, r.servings, r.steps, r.version,
        COALESCE((SELECT json_agg(json_build_object('foodId', i.food_id, 'quantity', i.quantity, 'unitId', i.unit_id) ORDER BY i.position)
                    FROM recipe_ingredients i WHERE i.recipe_id = r.id), '[]') AS ingredients
       FROM recipes r WHERE r.household_id = $1 AND r.deleted_at IS NULL ORDER BY r.id`,
    [household.id],
  );

export const allMeals = (household) =>
  query(
    `SELECT m.id, m.plan_date AS date, m.meal, m.recipe_id AS "recipeId", m.servings, m.version
       FROM meal_plans m JOIN recipes r ON r.id = m.recipe_id AND r.deleted_at IS NULL
      WHERE m.household_id = $1 AND m.plan_date >= $2 ORDER BY m.plan_date, m.id`,
    [household.id, addDays(today(), -DAYS_BACK)],
  );

/** Trùng thì cơ sở dữ liệu từ chối, kể cả khi hai người bấm cùng lúc. */
async function unique(run, onDuplicate) {
  try {
    return await tx(run);
  } catch (e) {
    if (e.code === '23505') return onDuplicate();
    throw e;
  }
}

const readServings = (body) => readInt(body, 'servings', 1, 100, 'Số người từ 1 đến 100');

// ---------- Công thức ----------

/** Mỗi dòng một bước. Số thứ tự hay gạch đầu dòng chép từ nơi khác thì bỏ, app tự đánh số. */
function readSteps(body) {
  const lines = (typeof body?.steps === 'string' ? body.steps : '').normalize('NFC').split(/\r?\n/);
  const steps = lines.map((l) => l.trim().replace(/^(\d{1,2}[.)]|[-•*])\s+/, '')).filter(Boolean).join('\n');
  if ([...steps].length > MAX_STEPS) fail(400, 'invalid', `Cách nấu dài tối đa ${MAX_STEPS.toLocaleString('vi-VN')} ký tự`, 'steps');
  return steps;
}

/** `old` là nguyên liệu đang có: món hay đơn vị vừa bị ẩn khỏi danh mục vẫn được giữ lại trong công thức cũ (BR-08). */
async function readIngredients(household, body, old = []) {
  const lines = Array.isArray(body?.ingredients) ? body.ingredients : [];
  if (!lines.length) fail(400, 'invalid', 'Thêm ít nhất một nguyên liệu', 'ingredients');
  if (lines.length > MAX_INGREDIENTS) fail(400, 'invalid', `Mỗi công thức tối đa ${MAX_INGREDIENTS} nguyên liệu`, 'ingredients');
  const out = [];
  for (const line of lines) {
    const before = old.find((o) => o.foodId === line?.foodId);
    const food = before ? { id: before.foodId, unit_id: before.unitId } : await readFood(household, line, 'lưu');
    if (out.some((x) => x.foodId === food.id)) fail(400, 'invalid', 'Mỗi nguyên liệu chỉ ghi một dòng', 'ingredients');
    out.push({ foodId: food.id, quantity: readQuantity(line), unitId: (await readUnit(line, food.unit_id)).id });
  }
  return out;
}

const readRecipe = async (household, body, old) => ({
  name: readText(body, 'name', { max: 100, empty: 'Đặt tên cho món' }),
  servings: readServings(body),
  steps: readSteps(body),
  ingredients: await readIngredients(household, body, old),
});

const sameName = (name) => () => fail(409, 'duplicate', `Nhà mình đã có công thức “${name}”`, 'name');

async function writeIngredients(id, ingredients) {
  await query('DELETE FROM recipe_ingredients WHERE recipe_id = $1', [id]);
  for (const [i, x] of ingredients.entries()) {
    await query('INSERT INTO recipe_ingredients (recipe_id, position, food_id, quantity, unit_id) VALUES ($1, $2, $3, $4, $5)', [id, i + 1, x.foodId, x.quantity, x.unitId]);
  }
}

async function lockRecipe(household, id) {
  const recipe = await one('SELECT * FROM recipes WHERE id = $1 AND household_id = $2 AND deleted_at IS NULL FOR UPDATE', [readId(id), household.id]);
  if (!recipe) fail(404, 'recipe_gone', 'Công thức này không còn nữa, có người vừa xóa rồi');
  return recipe;
}

/** Trả về mã công thức mới; gửi lại cùng một mã lần gửi thì nhận lại đúng công thức đó. */
export async function createRecipe(user, household, body) {
  const key = readKey(body, 'requestId');
  const name = readText(body, 'name', { max: 100, empty: 'Đặt tên cho món' });
  return unique(() => once(household, key, async () => {
    const r = await readRecipe(household, body);
    const { n } = await one('SELECT count(*) AS n FROM recipes WHERE household_id = $1 AND deleted_at IS NULL', [household.id]);
    if (n >= MAX_RECIPES) fail(400, 'too_many', `Mỗi nhà lưu tối đa ${MAX_RECIPES} công thức`);
    const { id } = await one('INSERT INTO recipes (household_id, name, servings, steps, created_by) VALUES ($1, $2, $3, $4, $5) RETURNING id', [household.id, r.name, r.servings, r.steps, user.id]);
    await writeIngredients(id, r.ingredients);
    return id;
  }), sameName(name));
}

export async function updateRecipe(household, { id }, body) {
  const name = readText(body, 'name', { max: 100, empty: 'Đặt tên cho món' });
  await unique(async () => {
    const old = await lockRecipe(household, id);
    const before = await query('SELECT food_id AS "foodId", quantity, unit_id AS "unitId" FROM recipe_ingredients WHERE recipe_id = $1 ORDER BY position', [old.id]);
    const r = await readRecipe(household, body, before);
    if (old.version !== body.version) {
      const saved = { name: old.name, servings: old.servings, steps: old.steps, ingredients: before };
      if (JSON.stringify(saved) === JSON.stringify(r)) return; // gửi lại lần đã lưu
      fail(409, 'changed', 'Công thức này vừa được sửa ở máy khác');
    }
    await query('UPDATE recipes SET name = $2, servings = $3, steps = $4, version = version + 1 WHERE id = $1', [old.id, r.name, r.servings, r.steps]);
    await writeIngredients(old.id, r.ingredients);
  }, sameName(name));
}

/** Các bữa đã xếp món này ẩn theo công thức, nên hoàn tác thì chúng trở lại. */
export async function removeRecipe(household, { id }) {
  await query("DELETE FROM recipes WHERE household_id = $1 AND deleted_at < now() - INTERVAL '1 day'", [household.id]);
  await query('UPDATE recipes SET deleted_at = now() WHERE id = $1 AND household_id = $2 AND deleted_at IS NULL', [readId(id), household.id]);
}

export async function restoreRecipe(household, { id }) {
  const back = await unique(
    () => one(
      `UPDATE recipes SET deleted_at = NULL WHERE id = $1 AND household_id = $2 AND (deleted_at IS NULL OR deleted_at > now() - INTERVAL '${UNDO_WINDOW}') RETURNING id`,
      [readId(id), household.id],
    ),
    () => fail(409, 'duplicate', 'Vừa có công thức khác cùng tên nên không lấy lại được'),
  );
  if (!back) fail(404, 'undo_gone', 'Không hoàn tác được nữa');
}

// ---------- Kế hoạch ----------

function readPlanDate(body) {
  const date = readDate(body, 'date', 'Ngày chưa đúng');
  if (date < addDays(today(), -DAYS_BACK) || date > addDays(today(), DAYS_AHEAD)) fail(400, 'invalid', 'Chỉ xếp được từ 8 tuần trước tới một năm sau', 'date');
  return date;
}

const mealExists = (recipe, meal, date) => () => {
  const [, m, d] = date.split('-').map(Number);
  fail(409, 'meal_exists', `${recipe.name} đã có trong bữa ${MEALS[meal]} ngày ${d}/${m} rồi`);
};

export async function addMeal(household, body) {
  const key = readKey(body, 'requestId');
  const date = readPlanDate(body);
  const meal = readChoice(body, 'meal', Object.keys(MEALS), 'Chọn bữa sáng, trưa hoặc tối');
  const servings = readServings(body);
  let recipe;
  await unique(() => once(household, key, async () => {
    recipe = await lockRecipe(household, body.recipeId);
    await query('INSERT INTO meal_plans (household_id, plan_date, meal, recipe_id, servings) VALUES ($1, $2, $3, $4, $5)', [household.id, date, meal, recipe.id, servings]);
  }), () => mealExists(recipe, meal, date)());
}

/** Dời sang ngày khác hoặc đổi số người (FR-11). */
export async function updateMeal(household, { id }, body) {
  const date = readPlanDate(body);
  const servings = readServings(body);
  let old;
  await unique(async () => {
    old = await one(
      `SELECT m.*, r.name FROM meal_plans m JOIN recipes r ON r.id = m.recipe_id AND r.deleted_at IS NULL
        WHERE m.id = $1 AND m.household_id = $2 FOR UPDATE OF m`,
      [readId(id), household.id],
    );
    if (!old) fail(404, 'meal_gone', 'Món này không còn trong kế hoạch, có người vừa bỏ ra rồi');
    if (old.version !== body.version) {
      if (old.plan_date === date && old.servings === servings) return; // gửi lại lần đã lưu
      fail(409, 'changed', 'Bữa này vừa được đổi ở máy khác. Đây là kế hoạch mới, bạn xem lại nhé.');
    }
    await query('UPDATE meal_plans SET plan_date = $2, servings = $3, version = version + 1 WHERE id = $1', [old.id, date, servings]);
  }, () => mealExists(old, old.meal, date)());
}

export async function removeMeal(household, { id }) {
  await query('DELETE FROM meal_plans WHERE id = $1 AND household_id = $2', [readId(id), household.id]);
}
