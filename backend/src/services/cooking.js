// Nấu xong thì trừ nguyên liệu trong tủ (FR-14): chỉ trừ những gì người dùng đã xem lại và đồng ý, hoàn tác được cả lần nấu.
import { one, query, tx } from '../db/index.js';
import { fail } from '../lib/errors.js';
import { readId, readInt, readKey, readQuantity } from '../lib/input.js';
import { takeFrom } from '../rules/cooking.js';
import { today } from '../rules/expiry.js';
import { putBack, takeRow } from './fridge.js';
import { insertLeftover, readLeftover } from './leftovers.js';
import { usableRecipe } from './meals.js';
import { once } from './once.js';

const MAX_ITEMS = 50;
const UNDO_WINDOW = '2 minutes';

/** Trả về mã của lần nấu; gửi lại cùng một mã lần gửi thì không trừ hai lần. */
export async function cook(user, household, body) {
  const key = readKey(body, 'requestId');
  const servings = readInt(body, 'servings', 1, 100, 'Số người từ 1 đến 100');
  const lines = Array.isArray(body?.items) ? body.items : [];
  if (lines.length > MAX_ITEMS) fail(400, 'invalid', `Mỗi lần trừ tối đa ${MAX_ITEMS} món`, 'items');
  const leftover = body.leftover == null ? null : readLeftover(body.leftover);
  if (leftover && leftover.servings > servings) fail(400, 'invalid', 'Phần còn thừa không thể nhiều hơn số phần đã nấu', 'leftover');
  return tx(() => once(household, key, async () => {
    const meal = body.mealId == null ? null : await lockMeal(household, body.mealId);
    const recipe = meal ? await one('SELECT * FROM recipes WHERE id = $1', [meal.recipe_id]) : await usableRecipe(household, body.recipeId);
    const { id } = await one('INSERT INTO cooked (household_id, recipe_id, name, servings, user_id, cooked_on) VALUES ($1, $2, $3, $4, $5, $6) RETURNING id', [household.id, recipe.id, recipe.name, servings, user.id, today()]);
    if (meal) await query('UPDATE meal_plans SET cooked_id = $2, servings = $3, version = version + 1 WHERE id = $1', [meal.id, id, servings]);
    for (const line of lines) await take(user, household, line, id);
    if (leftover) await insertLeftover(user, household, recipe.name, leftover, id);
    return id;
  }));
}

async function lockMeal(household, id) {
  const meal = await one('SELECT m.* FROM meal_plans m JOIN recipes r ON r.id = m.recipe_id AND r.deleted_at IS NULL WHERE m.id = $1 AND m.household_id = $2 FOR UPDATE OF m', [readId(id), household.id]);
  if (!meal) fail(404, 'meal_gone', 'Món này không còn trong kế hoạch, có người vừa bỏ ra rồi');
  if (meal.cooked_id) fail(409, 'meal_cooked', 'Có người vừa ghi bữa này là đã nấu rồi, tủ chỉ trừ một lần');
  return meal;
}

async function take(user, household, line, cookedId) {
  const quantity = readQuantity(line);
  const food = await one('SELECT id, name FROM foods WHERE id = $1', [readId(line.foodId)]);
  const units = new Map((await query('SELECT id, kind, factor FROM units')).map((u) => [u.id, u]));
  const unit = units.get(line.unitId);
  if (!food || !unit) fail(400, 'invalid', 'Món hoặc đơn vị chưa đúng', 'items');
  const rows = await query('SELECT * FROM fridge_items WHERE household_id = $1 AND food_id = $2 ORDER BY id FOR UPDATE', [household.id, food.id]);
  const conversions = await query('SELECT unit_id AS "unitId", kind, factor FROM food_conversions WHERE food_id = $1', [food.id]);
  const { takes, short } = takeFrom(rows.map((r) => ({ id: r.id, quantity: r.quantity, unit: units.get(r.unit_id), expiresOn: r.expires_on })), quantity, unit, conversions, today());
  if (short) fail(409, 'stock_changed', `${food.name} trong tủ vừa thay đổi, không còn đủ để trừ. Bạn xem lại nhé.`);
  for (const t of takes) await takeRow(user, rows.find((r) => r.id === t.id), t.quantity, 'used', cookedId);
}

/** Mọi nguyên liệu về lại tủ, phần thừa vừa cất và dấu "đã nấu" cũng bỏ. */
export async function undoCook(household, { id }) {
  await tx(async () => {
    const cooked = await one(`SELECT id FROM cooked WHERE id = $1 AND household_id = $2 AND created_at > now() - INTERVAL '${UNDO_WINDOW}' FOR UPDATE`, [readId(id), household.id]);
    if (!cooked) fail(404, 'undo_gone', 'Không hoàn tác được nữa');
    for (const h of await query('DELETE FROM stock_history WHERE cooked_id = $1 AND taken IS NOT NULL RETURNING *', [cooked.id])) await putBack(h);
    await query('DELETE FROM leftovers WHERE cooked_id = $1', [cooked.id]);
    await query('UPDATE meal_plans SET version = version + 1 WHERE cooked_id = $1', [cooked.id]);
    await query('DELETE FROM cooked WHERE id = $1', [cooked.id]);
  });
}
