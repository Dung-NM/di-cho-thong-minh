// Danh mục thực phẩm, loại, đơn vị (FR-16, BR-08, BR-14).
import { one, query, tx } from '../db/index.js';
import { fail } from '../lib/errors.js';
import { readBool, readChoice, readFactor, readId, readText } from '../lib/input.js';

const isUnique = (e) => e.code === '23505';
const isInUse = (e) => e.code === '23503';
const missing = () => fail(404, 'not_found', 'Mục này không còn trong danh mục');

// ---------- Đọc ----------

const DAYS = (t) => `json_build_object('cool', ${t}.days_cool, 'freezer', ${t}.days_freezer, 'pantry', ${t}.days_pantry)`;

// Nơi một món hay đơn vị có thể đang được dùng. Khóa ngoại mới là thứ chặn xóa, đây chỉ để app biết hiện nút nào.
const FOOD_USES = ['shopping_items', 'fridge_items', 'stock_history', 'recipe_ingredients'];
const UNIT_USES = ['foods', 'food_conversions', ...FOOD_USES];
const usedIn = (tables, column, id) => `(${tables.map((t) => `EXISTS (SELECT 1 FROM ${t} x WHERE x.${column} = ${id})`).join(' OR ')})`;

const UNITS = `SELECT u.id, u.name, u.kind, u.factor, u.is_base AS "isBase", u.hidden_at IS NOT NULL AS hidden`;
const CATEGORIES = `SELECT c.id, c.name, c.art, c.needs_expiry AS "needsExpiry", ${DAYS('c')} AS days, c.storage_tip AS tip, c.hidden_at IS NOT NULL AS hidden`;
const FOODS = `SELECT f.id, f.name, f.art, f.category_id AS "categoryId", f.unit_id AS "unitId", f.default_location AS location,
    f.household_id IS NOT NULL AS "isPrivate", f.hidden_at IS NOT NULL AS hidden, f.storage_tip AS tip,
    CASE WHEN f.own_days THEN json_build_object('needsExpiry', COALESCE(f.needs_expiry, TRUE), 'days', ${DAYS('f')}) END AS own,
    COALESCE((SELECT json_agg(json_build_object('unitId', k.unit_id, 'kind', k.kind, 'factor', k.factor) ORDER BY k.unit_id)
                FROM food_conversions k WHERE k.food_id = f.id), '[]') AS conversions,
    (SELECT json_build_object('kcal', n.kcal * n.edible, 'protein', n.protein * n.edible, 'fat', n.fat * n.edible, 'carb', n.carb * n.edible, 'unitGrams', n.unit_grams)
       FROM food_nutrition n WHERE n.food_id = f.id) AS nutrition`;

/** Toàn bộ danh mục chung, kể cả mục đang ẩn. Món riêng của các gia đình không lộ ra ở đây. */
export async function forAdmin() {
  return {
    units: await query(`${UNITS}, ${usedIn(UNIT_USES, 'unit_id', 'u.id')} AS "inUse" FROM units u ORDER BY u.id`),
    categories: await query(`${CATEGORIES}, ${usedIn(['foods'], 'category_id', 'c.id')} AS "inUse" FROM categories c ORDER BY c.id`),
    foods: await query(`${FOODS}, ${usedIn(FOOD_USES, 'food_id', 'f.id')} AS "inUse" FROM foods f WHERE f.household_id IS NULL ORDER BY f.category_id, f.id`),
  };
}

/** Những món nhà này chọn được. Món, loại, đơn vị đang ẩn mà tủ, danh sách mua hay công thức còn dùng tới thì vẫn gửi kèm, có đánh dấu `hidden`. */
export async function forHousehold(household) {
  return {
    units: await query(`${UNITS} FROM units u ORDER BY u.id`),
    categories: await query(`${CATEGORIES} FROM categories c ORDER BY c.id`),
    foods: await query(`${FOODS} FROM foods f
      WHERE (f.household_id IS NULL OR f.household_id = $1)
        AND (f.hidden_at IS NULL OR EXISTS (SELECT 1 FROM fridge_items i WHERE i.food_id = f.id AND i.household_id = $1)
          OR EXISTS (SELECT 1 FROM shopping_items s JOIN shopping_lists l ON l.id = s.list_id WHERE s.food_id = f.id AND l.household_id = $1)
          OR EXISTS (SELECT 1 FROM recipe_ingredients g JOIN recipes r ON r.id = g.recipe_id WHERE g.food_id = f.id AND (r.household_id = $1 OR r.household_id IS NULL)))
      ORDER BY f.category_id, f.id`, [household.id]),
  };
}

/** Các món đã từng mua, dùng hay bỏ, kể cả món nay đã ẩn. */
export async function forStats(foodIds) {
  return {
    units: await query(`${UNITS} FROM units u ORDER BY u.id`),
    categories: await query(`${CATEGORIES} FROM categories c ORDER BY c.id`),
    foods: await query(`${FOODS} FROM foods f WHERE f.id = ANY($1::bigint[]) ORDER BY f.id`, [foodIds]),
  };
}

// ---------- Phần chung của ba bảng ----------

/** Ẩn, hiện, xóa giống nhau ở cả ba bảng; `scope` chặn đụng vào dòng không thuộc danh mục chung. */
const shelf = (table, scope, inUse) => ({
  async setHidden(id, body) {
    const hidden = readBool(body, 'hidden');
    const row = await one(`UPDATE ${table} SET hidden_at = CASE WHEN $2 THEN COALESCE(hidden_at, now()) END WHERE id = $1 AND ${scope} RETURNING id`, [readId(id), hidden]);
    if (!row) missing();
  },
  /** BR-08: đang được dùng thì cơ sở dữ liệu từ chối xóa, kể cả khi vừa có người dùng ngay lúc này. */
  async remove(id) {
    try {
      if (!(await one(`DELETE FROM ${table} WHERE id = $1 AND ${scope} RETURNING id`, [readId(id)]))) missing();
    } catch (e) {
      if (isInUse(e)) fail(409, 'in_use', inUse);
      throw e;
    }
  },
});

/** Trùng tên thì chỉ ra mục đã có, nhất là khi nó đang ẩn nên không thấy trong danh sách. */
async function saving(name, findSame, run) {
  try {
    return await run();
  } catch (e) {
    if (!isUnique(e)) throw e;
    const same = await findSame();
    fail(409, 'duplicate', same?.hidden_at ? `“${same.name}” đã có nhưng đang ẩn. Bạn mở mục đó rồi bấm Hiện lại.` : `Đã có “${same?.name ?? name}” trong danh mục`, 'name');
  }
}

const PLACES = ['cool', 'freezer', 'pantry'];
const MAX_DAYS = 3650;

/** { needsExpiry, days: { cool, freezer, pantry } }; nơi để trống là không gợi ý hạn. */
function readShelfLife(from) {
  const needsExpiry = readBool(from, 'needsExpiry');
  const days = PLACES.map((p) => {
    const n = needsExpiry ? (from.days?.[p] ?? null) : null;
    if (n !== null && !(Number.isInteger(n) && n >= 1 && n <= MAX_DAYS)) fail(400, 'invalid', `Số ngày bảo quản từ 1 đến ${MAX_DAYS}`, 'days');
    return n;
  });
  return [needsExpiry, ...days];
}

// ---------- Đơn vị ----------

const readUnit = (body) => {
  const name = readText(body, 'name', { max: 20, empty: 'Nhập tên đơn vị' });
  const kind = readChoice(body, 'kind', ['mass', 'volume', 'count'], 'Chọn kiểu đơn vị');
  return { name, kind, factor: kind === 'count' ? null : readFactor(body.factor, 'factor') };
};
const sameUnit = (name) => () => one('SELECT name, hidden_at FROM units WHERE lower(btrim(name)) = lower($1)', [name]);

export const units = {
  ...shelf('units', 'NOT is_base', 'Đơn vị này đang được dùng nên chỉ ẩn được, không xóa được'),
  async create(body) {
    const { name, kind, factor } = readUnit(body);
    await saving(name, sameUnit(name), () => query('INSERT INTO units (name, kind, factor) VALUES ($1, $2, $3)', [name, kind, factor]));
  },
  /** Đang được dùng thì chỉ đổi được tên: đổi hệ số sẽ làm sai mọi số lượng đã nhập. */
  async update(id, body) {
    const { name, kind, factor } = readUnit(body);
    await saving(name, sameUnit(name), () => tx(async () => {
      const old = await one('SELECT * FROM units WHERE id = $1 AND NOT is_base FOR UPDATE', [readId(id)]); // khóa để không ai kịp dùng thêm
      if (!old) missing();
      if (old.kind !== kind || old.factor !== factor) {
        const { used } = await one(`SELECT ${usedIn(UNIT_USES, 'unit_id', '$1')} AS used`, [old.id]);
        if (used) fail(409, 'in_use', 'Đơn vị này đang được dùng nên chỉ đổi được tên');
      }
      await query('UPDATE units SET name = $2, kind = $3, factor = $4 WHERE id = $1', [old.id, name, kind, factor]);
    }));
  },
};

// ---------- Loại ----------

/** Cách bảo quản, để trống được. */
const readTip = (body) => (typeof body?.tip === 'string' && body.tip.trim() ? readText(body, 'tip', { max: 300 }) : null);
const readCategory = (body) => [readText(body, 'name', { max: 50, empty: 'Nhập tên loại' }), ...readShelfLife(body), readTip(body)];
const sameCategory = (name) => () => one('SELECT name, hidden_at FROM categories WHERE lower(btrim(name)) = lower($1)', [name]);

export const categories = {
  ...shelf('categories', 'TRUE', 'Loại này đang có thực phẩm nên chỉ ẩn được, không xóa được'),
  async create(body) {
    const row = readCategory(body);
    await saving(row[0], sameCategory(row[0]), () => query('INSERT INTO categories (name, needs_expiry, days_cool, days_freezer, days_pantry, storage_tip) VALUES ($1, $2, $3, $4, $5, $6)', row));
  },
  async update(id, body) {
    const row = readCategory(body);
    const done = await saving(row[0], sameCategory(row[0]), () =>
      one('UPDATE categories SET name = $2, needs_expiry = $3, days_cool = $4, days_freezer = $5, days_pantry = $6, storage_tip = $7 WHERE id = $1 RETURNING id', [readId(id), ...row]));
    if (!done) missing();
  },
};

// ---------- Thực phẩm ----------

/** Loại hoặc đơn vị được chọn phải còn trong danh mục; đang ẩn thì chỉ giữ lại được, không chọn mới được. */
async function readRef(table, body, field, message, current) {
  const id = body?.[field];
  const row = Number.isSafeInteger(id) ? await one(`SELECT * FROM ${table} WHERE id = $1`, [id]) : null;
  if (!row || (row.hidden_at && id !== current)) fail(400, 'invalid', message, field);
  return row;
}

async function readFood(body, old) {
  const name = readText(body, 'name', { max: 80, empty: 'Nhập tên thực phẩm' });
  const category = await readRef('categories', body, 'categoryId', 'Chọn loại', old?.category_id);
  const unit = await readRef('units', body, 'unitId', 'Chọn đơn vị', old?.unit_id);
  return { name, category, unit };
}

/** Quy đổi riêng cho đơn vị hay dùng, ví dụ 1 củ = 150 g. */
function readConversion(body, unit) {
  const c = body?.conversion ?? null;
  if (!c || unit.kind !== 'count') return null;
  return { kind: readChoice(c, 'kind', ['mass', 'volume'], 'Chọn g hoặc ml'), factor: readFactor(c.factor, 'conversion') };
}

/** Nơi cất gợi ý cho món mới: loại không để ngăn mát thì là kệ bếp. */
const placeFor = (category) => (category.days_cool === null && category.days_freezer === null ? 'pantry' : 'cool');

const insertFood = (name, category, unit, householdId, userId) =>
  one('INSERT INTO foods (name, category_id, unit_id, default_location, household_id, created_by) VALUES ($1, $2, $3, $4, $5, $6) RETURNING id', [name, category.id, unit.id, placeFor(category), householdId, userId]);

async function writeDetails(foodId, body, unit) {
  const own = body?.own ?? null;
  const [needs, ...days] = own ? readShelfLife(own) : [null, null, null, null];
  await query('UPDATE foods SET own_days = $2, needs_expiry = $3, days_cool = $4, days_freezer = $5, days_pantry = $6, storage_tip = $7 WHERE id = $1', [foodId, own !== null, needs, ...days, readTip(body)]);
  const c = readConversion(body, unit);
  await query('DELETE FROM food_conversions WHERE food_id = $1 AND unit_id = $2', [foodId, unit.id]);
  if (c) await query('INSERT INTO food_conversions (food_id, unit_id, kind, factor) VALUES ($1, $2, $3, $4)', [foodId, unit.id, c.kind, c.factor]);
}

const sameFood = (name) => () => one('SELECT name, hidden_at FROM foods WHERE household_id IS NULL AND lower(btrim(name)) = lower($1)', [name]);

export const foods = {
  ...shelf('foods', 'household_id IS NULL', 'Món này đang được dùng nên chỉ ẩn được, không xóa được'),
  async create(body, user) {
    const { name, category, unit } = await readFood(body);
    await saving(name, sameFood(name), () => tx(async () => {
      const { id } = await insertFood(name, category, unit, null, user.id);
      await writeDetails(id, body, unit);
    }));
  },
  async update(id, body) {
    const old = await one('SELECT * FROM foods WHERE id = $1 AND household_id IS NULL', [readId(id)]);
    if (!old) missing();
    const { name, category, unit } = await readFood(body, old);
    await saving(name, sameFood(name), () => tx(async () => {
      if (!(await one('UPDATE foods SET name = $2, category_id = $3, unit_id = $4 WHERE id = $1 RETURNING id', [old.id, name, category.id, unit.id]))) missing();
      await writeDetails(old.id, body, unit);
    }));
  },
};

/** BR-14: món riêng của một nhà. Tên trùng món nhà này đã thấy thì trả về món đó, không tạo thêm. */
export async function addPrivateFood(user, household, body) {
  const { name, category, unit } = await readFood(body);
  const find = () => one(
    `${FOODS} FROM foods f WHERE f.hidden_at IS NULL AND (f.household_id IS NULL OR f.household_id = $1) AND lower(btrim(f.name)) = lower($2)
      ORDER BY f.household_id NULLS LAST LIMIT 1`,
    [household.id, name],
  );
  const same = await find();
  if (same) return { food: same, existed: true };
  const hidden = await one('SELECT 1 FROM foods WHERE household_id = $1 AND hidden_at IS NOT NULL AND lower(btrim(name)) = lower($2)', [household.id, name]);
  if (hidden) fail(409, 'food_hidden', `“${name}” đang bị quản trị viên ẩn. Bạn chọn món có sẵn hoặc đặt tên khác nhé.`, 'name');
  try {
    const { id } = await insertFood(name, category, unit, household.id, user.id);
    return { food: await one(`${FOODS} FROM foods f WHERE f.id = $1`, [id]), existed: false };
  } catch (e) {
    if (isUnique(e)) return { food: await find(), existed: true }; // hai người trong nhà cùng thêm một lúc
    throw e;
  }
}
