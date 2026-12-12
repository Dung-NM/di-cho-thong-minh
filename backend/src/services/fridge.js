// Tủ lạnh của một nhà (FR-07, FR-08, FR-20, FR-21).
import { one, query, tx } from '../db/index.js';
import { fail } from '../lib/errors.js';
import { readBool, readChoice, readDate, readId, readKey, readQuantity } from '../lib/input.js';
import { estimateExpiry, today, usableOn } from '../rules/expiry.js';
import { convert } from '../rules/units.js';
import { forHousehold } from './catalog.js';
import { allMeals, allRecipes, favourites, library } from './meals.js';
import { allLeftovers } from './leftovers.js';
import { once } from './once.js';
import { allLists } from './shopping.js';
import { suggestions } from './suggest.js';
import { conflicts, eatersOf } from './eating.js';
import { aiName, ready } from './ai.js';

const PLACES = ['cool', 'freezer', 'pantry'];
const MAX_AT_ONCE = 100;
/** App cho hoàn tác trong 10 giây; máy chủ chờ lâu hơn để mạng chậm hay phải bấm lại vẫn kịp. */
const UNDO_WINDOW = '2 minutes';

const ITEMS = `SELECT i.id, i.food_id AS "foodId", i.quantity, i.unit_id AS "unitId", i.location, i.stored_on AS "storedOn",
    i.expires_on AS "expiresOn", i.expiry_source IS NOT DISTINCT FROM 'estimated' AS estimated, i.version
  FROM fridge_items i WHERE i.household_id = $1 ORDER BY i.id`;

/** Mọi thứ app cần trong một lần gọi: tên món luôn khớp với tủ, danh sách và công thức, mất mạng vẫn xem được đủ. */
export async function everything(user, household) {
  const view = {
    catalog: await forHousehold(household),
    items: await query(ITEMS, [household.id]),
    leftovers: await allLeftovers(household),
    lists: await allLists(household),
    recipes: await allRecipes(household),
    library: await library(household),
    favourites: await favourites(user),
    meals: await allMeals(household),
    usual: await query(
      `SELECT u.food_id AS "foodId", u.quantity, u.unit_id AS "unitId", u.location
         FROM household_usuals u WHERE u.household_id = $1 ORDER BY u.times DESC, u.last_at DESC, u.food_id`,
      [household.id],
    ),
    common: (await query('SELECT id FROM foods WHERE common_rank IS NOT NULL AND household_id IS NULL AND hidden_at IS NULL ORDER BY common_rank')).map((r) => r.id),
  };
  const eating = await eatersOf(household), clashes = conflicts(eating, view);
  return { ...view, me: { id: user.id, isOwner: household.owner_id === user.id }, eating, conflicts: clashes, ai: ready(), aiName: aiName(), suggestions: suggestions(household, { ...view, conflicts: clashes }) };
}

// ---------- Cất vào ----------

/** Lần mua hay cất gần nhất của một món: xếp mục Hay mua và điền sẵn cho lần sau. */
export const remember = (household, foodId, quantity, unitId, location) =>
  query(
    `INSERT INTO household_usuals (household_id, food_id, quantity, unit_id, location) VALUES ($1, $2, $3, $4, $5)
     ON CONFLICT (household_id, food_id) DO UPDATE
       SET times = household_usuals.times + 1, quantity = EXCLUDED.quantity, unit_id = EXCLUDED.unit_id, location = EXCLUDED.location, last_at = now()`,
    [household.id, foodId, quantity, unitId, location],
  );

const FOOD = `SELECT f.*, c.needs_expiry AS cat_needs, c.days_cool AS cat_cool, c.days_freezer AS cat_freezer, c.days_pantry AS cat_pantry
  FROM foods f JOIN categories c ON c.id = f.category_id
 WHERE f.id = $1 AND f.hidden_at IS NULL AND (f.household_id IS NULL OR f.household_id = $2)`;
/** Món nhà này còn chọn được. */
export async function readFood(household, line, retry) {
  const food = Number.isSafeInteger(line?.foodId) ? await one(FOOD, [line.foodId, household.id]) : null;
  if (!food) fail(409, 'food_gone', `Có món không còn trong danh mục. Bạn xem lại rồi ${retry} tiếp nhé.`);
  return food;
}

const categoryIn = (f) => ({ needs_expiry: f.cat_needs, days_cool: f.cat_cool, days_freezer: f.cat_freezer, days_pantry: f.cat_pantry });

/** Đơn vị đang ẩn chỉ dùng tiếp được khi món vốn đang dùng nó. */
export async function readUnit(line, current) {
  const id = line?.unitId;
  const unit = Number.isSafeInteger(id) ? await one('SELECT * FROM units WHERE id = $1', [id]) : null;
  if (!unit || (unit.hidden_at && id !== current)) fail(400, 'invalid', 'Đơn vị này không còn trong danh mục', 'unitId'); // BR-01
  return unit;
}

export const readPlace = (line) => readChoice(line, 'location', PLACES, 'Chọn nơi cất');

/** FR-20: cất nhiều món một lần, mỗi món một dòng riêng. Có một món sai thì không cất món nào. */
export async function store(user, household, body) {
  const key = readKey(body, 'requestId');
  const lines = Array.isArray(body?.items) ? body.items : [];
  if (!lines.length) fail(400, 'invalid', 'Chọn ít nhất một món', 'items');
  if (lines.length > MAX_AT_ONCE) fail(400, 'invalid', `Mỗi lần cất tối đa ${MAX_AT_ONCE} món`, 'items');
  const day = today();
  await tx(() => once(household, key, async () => {
    for (const line of lines) {
      const food = await readFood(household, line, 'cất');
      const quantity = readQuantity(line);
      const unit = await readUnit(line, food.unit_id);
      const location = readPlace(line);
      const expiresOn = estimateExpiry(food, categoryIn(food), location, day);
      await query(
        `INSERT INTO fridge_items (household_id, food_id, quantity, unit_id, location, stored_on, expires_on, expiry_source, added_by)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
        [household.id, food.id, quantity, unit.id, location, day, expiresOn, expiresOn && 'estimated', user.id],
      );
      await remember(household, food.id, quantity, unit.id, location);
    }
  }));
}

// ---------- Sửa, lấy ra ----------

const locked = (household, id) => one('SELECT * FROM fridge_items WHERE id = $1 AND household_id = $2 FOR UPDATE', [readId(id), household.id]);
const itemGone = () => fail(404, 'item_gone', 'Món này không còn trong tủ, có người vừa lấy ra rồi');
const changed = () => fail(409, 'changed', 'Món này vừa được sửa ở máy khác. Đây là số mới, bạn xem lại nhé.');

/** Hạn gửi lên là đúng ngày người dùng đang thấy; `estimated` nói ngày đó do app gợi ý hay do người dùng nhập. */
export function readExpiry(body) {
  const expiresOn = body?.expiresOn == null ? null : readDate(body, 'expiresOn', 'Hạn dùng chưa đúng');
  return [expiresOn, expiresOn && (readBool(body, 'estimated') ? 'estimated' : 'user')];
}

/** FR-07. Người lưu sau mà chưa thấy số mới thì bị từ chối, không ghi đè lên nhau. */
export async function update(household, id, body) {
  const quantity = readQuantity(body);
  const location = readPlace(body);
  const [expiresOn, source] = readExpiry(body);
  await tx(async () => {
    const old = await locked(household, id);
    if (!old) itemGone();
    const unit = await readUnit(body, old.unit_id);
    if (old.version !== body.version) {
      // Gửi lại lần đã lưu xong mà app chưa kịp nghe trả lời thì coi như xong.
      const same = old.quantity === quantity && old.unit_id === unit.id && old.location === location && old.expires_on === expiresOn && old.expiry_source === source;
      if (same) return;
      changed();
    }
    const day = today();
    await query(
      `UPDATE fridge_items SET quantity = $2, unit_id = $3, location = $4, expires_on = $5, expiry_source = $6, stored_on = $7, version = version + 1 WHERE id = $1`,
      [old.id, quantity, unit.id, location, expiresOn, source, old.location === location ? old.stored_on : day],
    );
    // Vừa cất xong mà đổi nơi hay đơn vị là đang chỉnh lại lần cất đó: lần sau điền theo cách mới.
    if (today(old.created_at) === day && (old.location !== location || old.unit_id !== unit.id)) {
      await query(
        'UPDATE household_usuals SET location = $3, unit_id = $4, quantity = CASE WHEN unit_id = $4 THEN quantity ELSE $5 END WHERE household_id = $1 AND food_id = $2',
        [household.id, old.food_id, location, unit.id, quantity],
      );
    }
  });
}

/** Bớt `quantity` khỏi một dòng trong tủ (hết thì xóa dòng) và ghi lịch sử kèm nguyên dòng cũ để hoàn tác. Trả về mã lịch sử. */
export async function takeRow(user, row, quantity, reason, cookedId = null) {
  const { id } = await one(
    `INSERT INTO stock_history (household_id, food_id, quantity, unit_id, reason, user_id, taken, cooked_id, expired)
     SELECT i.household_id, i.food_id, $2, i.unit_id, $3, $4, to_jsonb(i), $5, $6 FROM fridge_items i WHERE i.id = $1 RETURNING id`,
    [row.id, quantity, reason, user.id, cookedId, !usableOn(row.expires_on, today())],
  );
  if (quantity >= row.quantity) await query('DELETE FROM fridge_items WHERE id = $1', [row.id]);
  else await query('UPDATE fridge_items SET quantity = quantity - $2, version = version + 1 WHERE id = $1', [row.id, quantity]);
  return id;
}

/** Đưa phần đã lấy ra về tủ: dòng cũ còn thì cộng lại, không còn thì dựng lại đúng dòng đó với phần vừa trả về. */
export async function putBack({ taken, quantity, unit_id: unitId, food_id: foodId }) {
  const row = await one('SELECT * FROM fridge_items WHERE id = $1 FOR UPDATE', [taken.id]);
  if (!row) {
    await query('INSERT INTO fridge_items OVERRIDING SYSTEM VALUE SELECT * FROM jsonb_populate_record(NULL::fridge_items, $1::jsonb)', [JSON.stringify({ ...taken, quantity })]);
    return;
  }
  const unit = (id) => one('SELECT id, kind, factor FROM units WHERE id = $1', [id]);
  const more = convert(quantity, await unit(unitId), await unit(row.unit_id), await query('SELECT unit_id AS "unitId", kind, factor FROM food_conversions WHERE food_id = $1', [foodId]));
  if (!more) fail(409, 'undo_gone', 'Có người vừa đổi đơn vị của món này nên không hoàn tác được');
  await query('UPDATE fridge_items SET quantity = quantity + $2, version = version + 1 WHERE id = $1', [row.id, more]);
}

/** Lấy cả món, hoặc chỉ `quantity` theo đơn vị đang ghi trong tủ. Trả về mã để hoàn tác. */
export async function takeOut(user, household, id, body) {
  const reason = readChoice(body, 'reason', ['used', 'discarded'], 'Chọn đã dùng hoặc bỏ đi');
  const quantity = body.quantity == null ? null : readQuantity(body);
  return tx(async () => {
    const old = await locked(household, id);
    if (!old) itemGone();
    if (old.version !== body.version) changed();
    if (quantity > old.quantity) fail(400, 'invalid', 'Trong tủ không còn nhiều vậy', 'quantity');
    return { undoId: await takeRow(user, old, quantity ?? old.quantity, reason) };
  });
}

/** Hoàn tác: món về đúng như trước, lịch sử không còn ghi lần lấy ra đó. */
export async function undoTakeOut(household, historyId) {
  await tx(async () => {
    const h = await one(
      `DELETE FROM stock_history WHERE id = $1 AND household_id = $2 AND taken IS NOT NULL AND cooked_id IS NULL AND happened_at > now() - INTERVAL '${UNDO_WINDOW}' RETURNING *`,
      [readId(historyId), household.id],
    );
    if (!h) fail(404, 'undo_gone', 'Không hoàn tác được nữa');
    await putBack(h);
  });
}
