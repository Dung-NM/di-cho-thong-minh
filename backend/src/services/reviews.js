// Quản trị viên xem lại nội dung người dùng tự nhập: thực phẩm riêng và công thức của các nhà.
// Chỉ thấy nội dung, không thấy nhà nào hay ai đã nhập (NFR-02).
import { one, query, tx } from '../db/index.js';
import { fail } from '../lib/errors.js';
import { readChoice, readId, readText } from '../lib/input.js';

const PAGE = 100;
const STATES = ['new', 'ok', 'hidden'];
/** Quá chừng này gam hoặc ml một người thì nhiều khả năng gõ nhầm số. */
const MUCH = 1500;
const MINE = 'household_id IS NOT NULL';

const FOODS = `SELECT f.id, f.name, f.review AS state, f.created_at AS "createdAt", f.category_id AS "categoryId", c.name AS category, u.name AS unit
  FROM foods f JOIN categories c ON c.id = f.category_id JOIN units u ON u.id = f.unit_id WHERE f.${MINE}`;
const RECIPES = `SELECT r.id, r.name, r.review AS state, r.review_note AS note, r.created_at AS "createdAt", r.version, r.servings, r.steps,
    (SELECT json_agg(json_build_object('name', f.name, 'quantity', i.quantity, 'unit', u.name, 'base', i.quantity * u.factor) ORDER BY i.position)
       FROM recipe_ingredients i JOIN foods f ON f.id = i.food_id JOIN units u ON u.id = i.unit_id WHERE i.recipe_id = r.id) AS ingredients
  FROM recipes r WHERE r.${MINE} AND r.deleted_at IS NULL`;

/** Những chỗ đáng ngờ, để quản trị viên biết nhìn vào đâu trước. */
export const doubts = ({ steps, servings, ingredients }) => [
  ...(steps ? [] : ['Chưa có cách nấu']),
  ...ingredients.filter((i) => i.base / servings > MUCH).map((i) => `${i.name}: ${i.quantity.toLocaleString('vi-VN')} ${i.unit} cho ${servings} người là nhiều bất thường`),
];

const recipeView = (r) => ({ ...r, type: 'recipe', doubts: doubts(r), ingredients: r.ingredients.map(({ base, ...i }) => i) });

/** Mới nhập trước. `counts` là số mục ở từng trạng thái. */
export async function list({ state }) {
  const at = STATES.includes(state) ? state : 'new';
  const counts = Object.fromEntries(STATES.map((s) => [s, 0]));
  for (const { review, n } of await query(
    `SELECT review, count(*) AS n FROM (SELECT review FROM foods WHERE ${MINE} UNION ALL SELECT review FROM recipes WHERE ${MINE} AND deleted_at IS NULL) x GROUP BY review`,
  )) counts[review] = n;
  const foods = await query(`${FOODS} AND f.review = $1 ORDER BY f.created_at DESC, f.id DESC LIMIT ${PAGE}`, [at]);
  const recipes = await query(`${RECIPES} AND r.review = $1 ORDER BY r.created_at DESC, r.id DESC LIMIT ${PAGE}`, [at]);
  const items = [...foods.map((f) => ({ ...f, type: 'food' })), ...recipes.map(recipeView)].sort((a, b) => b.createdAt - a.createdAt).slice(0, PAGE);
  return { counts, items };
}

const gone = () => fail(404, 'not_found', 'Mục này không còn nữa, người nhập vừa xóa rồi');

/** Quản trị viên sửa được tên và loại cho đúng. Món bị ẩn thì chỗ đang dùng vẫn giữ, chỉ không chọn thêm được. */
async function decideFood(id, state, body) {
  const old = await one(`SELECT * FROM foods WHERE id = $1 AND ${MINE} FOR UPDATE`, [id]);
  if (!old) gone();
  const name = body.name === undefined ? old.name : readText(body, 'name', { max: 80, empty: 'Nhập tên thực phẩm' });
  const category = body.categoryId === undefined ? old.category_id : body.categoryId;
  if (category !== old.category_id && !(Number.isSafeInteger(category) && (await one('SELECT 1 FROM categories WHERE id = $1 AND hidden_at IS NULL', [category])))) fail(400, 'invalid', 'Chọn loại', 'categoryId');
  await query('UPDATE foods SET name = $2, category_id = $3, review = $4, hidden_at = CASE WHEN $5 THEN COALESCE(hidden_at, now()) END WHERE id = $1', [id, name, category, state, state === 'hidden']);
}

/** Công thức bị ẩn thì phải nói lý do; nhà đó sửa rồi lưu là dùng lại được và quay về chờ duyệt. */
async function decideRecipe(id, state, body) {
  const old = await one(`SELECT version FROM recipes WHERE id = $1 AND ${MINE} AND deleted_at IS NULL FOR UPDATE`, [id]);
  if (!old) gone();
  if (old.version !== body.version) fail(409, 'changed', 'Công thức vừa được người nhập sửa. Bạn xem lại bản mới nhé.');
  const hide = state === 'hidden';
  const note = hide ? readText(body, 'note', { max: 200, empty: 'Ghi lý do để người nhập biết mà sửa' }) : null;
  await query('UPDATE recipes SET review = $2, review_note = $3, hidden_at = CASE WHEN $4 THEN COALESCE(hidden_at, now()) END WHERE id = $1', [id, state, note, hide]);
}

export async function decide({ type, id }, body) {
  const state = readChoice(body, 'state', ['ok', 'hidden'], 'Chọn duyệt hoặc ẩn');
  const run = { food: decideFood, recipe: decideRecipe }[type] ?? gone();
  try {
    await tx(() => run(readId(id), state, body));
  } catch (e) {
    if (e.code === '23505') fail(409, 'duplicate', 'Nhà này đã có món khác cùng tên đó', 'name');
    throw e;
  }
}
