// Lập danh sách mua từ kế hoạch bữa ăn (FR-12). Không đụng tới tủ lạnh và kế hoạch.
import { createHash } from 'node:crypto';
import { one, query, tx } from '../db/index.js';
import { fail } from '../lib/errors.js';
import { readKey, readQuantity } from '../lib/input.js';
import { today } from '../rules/expiry.js';
import { planNeeds } from '../rules/needs.js';
import { once } from './once.js';
import { MAX_ITEMS, readName, readSpan } from './shopping.js';

function readDays(body) {
  const span = readSpan(body);
  if (span.startsOn < today()) fail(400, 'invalid', 'Chọn từ hôm nay trở đi', 'startsOn');
  return span;
}

const byId = (rows) => new Map(rows.map((r) => [r.id, r]));

async function calculate(household, { startsOn, endsOn }) {
  const uses = await query(
    `SELECT m.id, m.plan_date AS day, m.servings, r.servings AS "for", i.food_id AS "foodId", i.quantity, i.unit_id AS "unitId"
       FROM meal_plans m JOIN recipes r ON r.id = m.recipe_id AND r.deleted_at IS NULL JOIN recipe_ingredients i ON i.recipe_id = r.id
      WHERE m.household_id = $1 AND m.cooked_id IS NULL AND m.plan_date BETWEEN $2 AND $3 ORDER BY m.plan_date, m.id, i.position`,
    [household.id, today(), endsOn],
  );
  const inside = uses.filter((u) => u.day >= startsOn), ids = [...new Set(inside.map((u) => u.foodId))];
  const foods = byId(await query(
    `SELECT f.id, f.unit_id AS "unitId", f.category_id AS "categoryId",
        COALESCE((SELECT json_agg(json_build_object('unitId', k.unit_id, 'kind', k.kind, 'factor', k.factor)) FROM food_conversions k WHERE k.food_id = f.id), '[]') AS conversions
       FROM foods f WHERE f.id = ANY($1)`,
    [ids],
  ));
  const units = byId(await query('SELECT id, kind, factor FROM units'));
  const stock = await query(
    'SELECT food_id AS "foodId", quantity, unit_id AS "unitId", expires_on AS "expiresOn" FROM fridge_items WHERE household_id = $1 AND food_id = ANY($2) ORDER BY id',
    [household.id, ids],
  );
  const lines = inside.map((u) => ({ day: u.day, foodId: u.foodId, unitId: u.unitId, quantity: (u.quantity * u.servings) / u.for }));
  // Dòng cần kiểm tra đứng trước, rồi xếp theo loại như lúc đi chợ.
  const rows = planNeeds({ lines, stock, foods, units })
    .sort((a, b) => b.check - a.check || foods.get(a.foodId).categoryId - foods.get(b.foodId).categoryId || a.foodId - b.foodId);
  // Bữa nấu trước những ngày này mà dùng chung đồ trong tủ thì lúc đó tủ có thể đã vơi.
  const shared = new Set(rows.filter((r) => r.have > 0).map((r) => r.foodId));
  const out = {
    startsOn,
    endsOn,
    meals: new Set(inside.map((u) => u.id)).size,
    earlier: new Set(uses.filter((u) => u.day < startsOn && shared.has(u.foodId)).map((u) => u.id)).size,
    rows,
  };
  return { ...out, stamp: createHash('sha256').update(JSON.stringify(out)).digest('hex').slice(0, 16) };
}

export const preview = (household, body) => calculate(household, readDays(body));

/**
 * Lưu những dòng người dùng giữ lại thành một danh sách nháp. `stamp` là dấu của bản đang xem: tủ hay kế hoạch
 * vừa đổi thì không lưu số cũ. Trả về mã danh sách; gửi lại cùng một mã lần gửi thì nhận lại đúng danh sách đó.
 */
export async function save(user, household, body) {
  const key = readKey(body, 'requestId');
  const name = readName(body);
  const span = readSpan(body);
  const lines = Array.isArray(body?.items) ? body.items : [];
  if (!lines.length) fail(400, 'invalid', 'Chọn ít nhất một món', 'items');
  if (lines.length > MAX_ITEMS) fail(400, 'invalid', `Mỗi danh sách tối đa ${MAX_ITEMS} món. Bạn chọn ít ngày hơn nhé.`, 'items');
  return tx(() => once(household, key, async () => {
    const now = await calculate(household, readDays(body));
    if (now.stamp !== body.stamp) fail(409, 'plan_changed', 'Tủ hoặc kế hoạch vừa thay đổi nên app đã tính lại. Bạn xem lại rồi lưu nhé.');
    const left = new Set(now.rows.map((r) => `${r.foodId}|${r.unitId}`));
    const { id } = await one(
      'INSERT INTO shopping_lists (household_id, name, starts_on, ends_on, from_plan, created_by) VALUES ($1, $2, $3, $4, TRUE, $5) RETURNING id',
      [household.id, name, span.startsOn, span.endsOn, user.id],
    );
    for (const line of lines) {
      if (!left.delete(`${line?.foodId}|${line?.unitId}`)) fail(400, 'invalid', 'Có món không nằm trong phần vừa tính', 'items');
      await query('INSERT INTO shopping_items (list_id, food_id, quantity, unit_id) VALUES ($1, $2, $3, $4)', [id, line.foodId, readQuantity(line), line.unitId]);
    }
    return id;
  }));
}
