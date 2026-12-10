// Công thức của nhà, công thức có sẵn và kế hoạch bữa ăn (FR-10, FR-11). Không việc nào ở đây đụng tới tủ lạnh hay danh sách mua.
import { one, query, tx } from '../db/index.js';
import { fail } from '../lib/errors.js';
import { readBool, readChoice, readDate, readId, readInt, readKey, readQuantity, readText } from '../lib/input.js';
import { addDays, today } from '../rules/expiry.js';
import { readFood, readUnit } from './fridge.js';
import { once } from './once.js';

const MAX_RECIPES = 300;
/** Công thức có sẵn gửi kèm cho mọi nhà để mất mạng vẫn xem được, nên không để quá nhiều. */
const MAX_SHARED = 300;
const MAX_INGREDIENTS = 50;
const MAX_STEPS = 5000;
/** App cho xem lại 8 tuần; thêm một ngày vì điện thoại có thể chưa sang ngày mới. */
const DAYS_BACK = 57;
const DAYS_AHEAD = 366;
/** App cho hoàn tác trong 10 giây; máy chủ chờ lâu hơn để mạng chậm vẫn kịp. */
const UNDO_WINDOW = '2 minutes';

export const MEALS = { breakfast: 'sáng', lunch: 'trưa', dinner: 'tối' };

/** Loại món, để xếp một bữa có đủ mặn, rau, canh. */
const KINDS = ['main', 'vegetable', 'soup', 'onebowl', 'light'];

const RECIPES = `SELECT r.id, r.name, r.servings, r.steps, r.version, r.kind,
    COALESCE((SELECT json_agg(json_build_object('foodId', i.food_id, 'quantity', i.quantity, 'unitId', i.unit_id) ORDER BY i.position)
                FROM recipe_ingredients i WHERE i.recipe_id = r.id), '[]') AS ingredients`;
/** Bao nhiêu nhà xếp món này vào kế hoạch: chỉ là một con số, không cho biết nhà nào. */
const HOMES = '(SELECT count(DISTINCT m.household_id) FROM meal_plans m WHERE m.recipe_id = r.id) AS homes';

/** Công thức nhà mình tự ghi. Cái bị quản trị viên ẩn vẫn gửi kèm lý do để nhà sửa lại. */
export const allRecipes = (household) =>
  query(`${RECIPES}, r.hidden_at IS NOT NULL AS hidden, r.review_note AS note FROM recipes r WHERE r.household_id = $1 AND r.deleted_at IS NULL ORDER BY r.id`, [household.id]);

/** Công thức có sẵn. Cái đang ẩn mà nhà này đã xếp vào kế hoạch thì vẫn gửi kèm, có đánh dấu `hidden`. */
export const library = (household) =>
  query(
    `${RECIPES}, r.hidden_at IS NOT NULL AS hidden, ${HOMES} FROM recipes r
      WHERE r.household_id IS NULL AND (r.hidden_at IS NULL OR EXISTS (SELECT 1 FROM meal_plans m WHERE m.recipe_id = r.id AND m.household_id = $1)) ORDER BY r.id`,
    [household.id],
  );

export const favourites = async (user) => (await query('SELECT recipe_id AS id FROM recipe_favourites WHERE user_id = $1 ORDER BY created_at DESC, recipe_id', [user.id])).map((r) => r.id);

export const allMeals = (household) =>
  query(
    `SELECT m.id, m.plan_date AS date, m.meal, m.recipe_id AS "recipeId", m.servings, m.version, m.cooked_id IS NOT NULL AS cooked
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
  kind: body?.kind == null ? null : readChoice(body, 'kind', KINDS, 'Loại món chưa đúng'),
  ingredients: await readIngredients(household, body, old),
});

const readName = (body) => readText(body, 'name', { max: 100, empty: 'Đặt tên cho món' });
const sameName = (name) => () => fail(409, 'duplicate', `Nhà mình đã có công thức “${name}”`, 'name');

async function writeIngredients(id, ingredients) {
  await query('DELETE FROM recipe_ingredients WHERE recipe_id = $1', [id]);
  for (const [i, x] of ingredients.entries()) {
    await query('INSERT INTO recipe_ingredients (recipe_id, position, food_id, quantity, unit_id) VALUES ($1, $2, $3, $4, $5)', [id, i + 1, x.foodId, x.quantity, x.unitId]);
  }
}

const recipeGone = () => fail(404, 'recipe_gone', 'Công thức này không còn nữa, có người vừa xóa rồi');

async function lockRecipe(household, id) {
  return (await one('SELECT * FROM recipes WHERE id = $1 AND household_id = $2 AND deleted_at IS NULL FOR UPDATE', [readId(id), household.id])) ?? recipeGone();
}

/** Công thức nhà này nấu được: của nhà hoặc có sẵn. Khóa chung để nhiều nhà cùng dùng một công thức có sẵn không phải chờ nhau. */
export async function usableRecipe(household, id) {
  const recipe = await one(
    `SELECT * FROM recipes WHERE id = $1 AND deleted_at IS NULL AND (household_id = $2 OR (household_id IS NULL AND hidden_at IS NULL)) FOR SHARE`,
    [readId(id), household.id],
  );
  if (recipe?.hidden_at) fail(409, 'recipe_hidden', 'Công thức này đang bị quản trị viên ẩn. Bạn mở công thức xem lý do rồi sửa lại nhé.');
  return recipe ?? recipeGone();
}

/** Trả về mã công thức mới; gửi lại cùng một mã lần gửi thì nhận lại đúng công thức đó. */
export async function createRecipe(user, household, body) {
  const key = readKey(body, 'requestId');
  const name = readName(body);
  return unique(() => once(household, key, async () => {
    const r = await readRecipe(household, body);
    const { n } = await one('SELECT count(*) AS n FROM recipes WHERE household_id = $1 AND deleted_at IS NULL', [household.id]);
    if (n >= MAX_RECIPES) fail(400, 'too_many', `Mỗi nhà lưu tối đa ${MAX_RECIPES} công thức`);
    return insertRecipe(user, household.id, r);
  }), sameName(name));
}

async function insertRecipe(user, householdId, r) {
  const { id } = await one('INSERT INTO recipes (household_id, name, servings, steps, kind, created_by) VALUES ($1, $2, $3, $4, $5, $6) RETURNING id', [householdId, r.name, r.servings, r.steps, r.kind, user.id]);
  await writeIngredients(id, r.ingredients);
  return id;
}

export const updateRecipe = (household, { id }, body) => saveRecipe(household, () => lockRecipe(household, id), body, sameName(readName(body)));

async function saveRecipe(household, lock, body, onDuplicate) {
  await unique(async () => {
    const old = await lock();
    const before = await query('SELECT food_id AS "foodId", quantity, unit_id AS "unitId" FROM recipe_ingredients WHERE recipe_id = $1 ORDER BY position', [old.id]);
    const r = await readRecipe(household, body, before);
    if (old.version !== body.version) {
      const saved = { name: old.name, servings: old.servings, steps: old.steps, kind: old.kind, ingredients: before };
      if (JSON.stringify(saved) === JSON.stringify(r)) return; // gửi lại lần đã lưu
      fail(409, 'changed', 'Công thức này vừa được sửa ở máy khác');
    }
    // Công thức của nhà sửa xong thì hiện lại và chờ duyệt lần nữa.
    await query(`UPDATE recipes SET name = $2, servings = $3, steps = $4, kind = $5, version = version + 1${old.household_id === null ? '' : ", review = 'new', review_note = NULL, hidden_at = NULL"} WHERE id = $1`, [old.id, r.name, r.servings, r.steps, r.kind]);
    await writeIngredients(old.id, r.ingredients);
  }, onDuplicate);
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

/** Yêu thích là của riêng từng người; bấm lại nhiều lần kết quả vẫn vậy. */
export async function setFavourite(user, household, id, body) {
  const on = readBool(body, 'favourite');
  await tx(async () => {
    if (!on) return query('DELETE FROM recipe_favourites WHERE user_id = $1 AND recipe_id = $2', [user.id, readId(id)]);
    const recipe = await usableRecipe(household, id);
    await query('INSERT INTO recipe_favourites (user_id, recipe_id) VALUES ($1, $2) ON CONFLICT DO NOTHING', [user.id, recipe.id]);
  });
}

// ---------- Công thức có sẵn, quản trị viên sửa ----------

/** Không thuộc nhà nào: nguyên liệu chỉ chọn được trong danh mục chung. */
const NOBODY = { id: null };
const USED = '(EXISTS (SELECT 1 FROM meal_plans m WHERE m.recipe_id = r.id) OR EXISTS (SELECT 1 FROM recipe_favourites f WHERE f.recipe_id = r.id))';
const sharedName = (name) => async () => {
  const same = await one('SELECT name, hidden_at FROM recipes WHERE household_id IS NULL AND deleted_at IS NULL AND lower(btrim(name)) = lower($1)', [name]);
  fail(409, 'duplicate', same?.hidden_at ? `“${same.name}” đã có nhưng đang ẩn. Bạn mở công thức đó rồi bấm Hiện lại.` : `Đã có công thức “${name}”`, 'name');
};

export const shared = {
  all: () => query(`${RECIPES}, r.hidden_at IS NOT NULL AS hidden, ${HOMES}, ${USED} AS "inUse" FROM recipes r WHERE r.household_id IS NULL ORDER BY r.id`),

  create(body, user) {
    const name = readName(body);
    return unique(async () => {
      const r = await readRecipe(NOBODY, body);
      const { n } = await one('SELECT count(*) AS n FROM recipes WHERE household_id IS NULL');
      if (n >= MAX_SHARED) fail(400, 'too_many', `Lưu tối đa ${MAX_SHARED} công thức có sẵn`);
      await insertRecipe(user, null, r);
    }, sharedName(name));
  },

  update: (id, body) =>
    saveRecipe(NOBODY, async () => (await one('SELECT * FROM recipes WHERE id = $1 AND household_id IS NULL FOR UPDATE', [readId(id)])) ?? recipeGone(), body, sharedName(readName(body))),

  async setHidden(id, body) {
    const hidden = readBool(body, 'hidden');
    const row = await one('UPDATE recipes SET hidden_at = CASE WHEN $2 THEN COALESCE(hidden_at, now()) END WHERE id = $1 AND household_id IS NULL RETURNING id', [readId(id), hidden]);
    if (!row) recipeGone();
  },

  /** Xóa sẽ kéo theo các bữa đã xếp ở mọi nhà, nên đang có người dùng thì chỉ cho ẩn. */
  async remove(id) {
    await tx(async () => {
      const r = await one(`SELECT r.id, ${USED} AS used FROM recipes r WHERE r.id = $1 AND r.household_id IS NULL FOR UPDATE OF r`, [readId(id)]);
      if (!r) recipeGone();
      if (r.used) fail(409, 'in_use', 'Đang có nhà dùng công thức này nên chỉ ẩn được, không xóa được');
      await query('DELETE FROM recipes WHERE id = $1', [r.id]);
    });
  },
};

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
    recipe = await usableRecipe(household, body.recipeId);
    await query('INSERT INTO meal_plans (household_id, plan_date, meal, recipe_id, servings) VALUES ($1, $2, $3, $4, $5)', [household.id, date, meal, recipe.id, servings]);
  }), () => mealExists(recipe, meal, date)());
}

/** Xếp một món của thực đơn, trong giao dịch của bên gọi; món đã có đúng bữa đó thì thôi. Trả về số món vừa thêm. */
export async function addDish(household, body) {
  const date = readPlanDate(body);
  const meal = readChoice(body, 'meal', Object.keys(MEALS), 'Chọn bữa sáng, trưa hoặc tối');
  const servings = readServings(body);
  const recipe = await usableRecipe(household, body.recipeId);
  return (await query('INSERT INTO meal_plans (household_id, plan_date, meal, recipe_id, servings) VALUES ($1, $2, $3, $4, $5) ON CONFLICT DO NOTHING RETURNING id', [household.id, date, meal, recipe.id, servings])).length;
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
    if (old.cooked_id) fail(409, 'meal_cooked', 'Bữa này đã nấu rồi nên không dời được nữa');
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
