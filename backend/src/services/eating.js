// Ăn uống của từng người trong nhà. Mỗi người tự ghi phần của mình; cả nhà xem được để tránh khi nấu.
import { query } from '../db/index.js';
import { fail } from '../lib/errors.js';
import { conflictsOf, groupsOf } from '../rules/diets.js';

const ALLERGIES = ['fish', 'shellfish', 'egg', 'milk', 'soy', 'peanut', 'sesame', 'wheat'];
const DIETS = ['vegetarian', 'vegan', 'no_beef', 'no_pork'];
const MAX_AVOID = 50;

/** Mọi người trong nhà, người chưa ghi gì thì để trống. Tên chỉ để app hiện, không đưa ra ngoài máy chủ. */
export const eatersOf = (household) =>
  query(
    `SELECT u.id AS "userId", u.name, to_json(COALESCE(p.allergies, '{}')) AS allergies, p.diet, COALESCE(p.taste, '') AS taste,
        to_json(ARRAY(SELECT f.id FROM foods f WHERE f.id = ANY(p.avoid) AND f.hidden_at IS NULL AND (f.household_id IS NULL OR f.household_id = $1) ORDER BY f.id)) AS avoid
       FROM household_members m JOIN users u ON u.id = m.user_id LEFT JOIN eating_prefs p ON p.user_id = u.id
      WHERE m.household_id = $1 ORDER BY m.joined_at, u.id`,
    [household.id],
  );

export async function saveEating(user, household, body) {
  const list = (field) => [...new Set(Array.isArray(body?.[field]) ? body[field] : [])];
  const allergies = list('allergies'), avoid = list('avoid'), diet = body?.diet ?? null;
  if (allergies.some((a) => !ALLERGIES.includes(a))) fail(400, 'invalid', 'Nhóm dị ứng chưa đúng', 'allergies');
  if (diet !== null && !DIETS.includes(diet)) fail(400, 'invalid', 'Chế độ ăn chưa đúng', 'diet');
  if (avoid.length > MAX_AVOID) fail(400, 'invalid', `Chọn tối đa ${MAX_AVOID} món không ăn`, 'avoid');
  if (avoid.some((id) => !Number.isSafeInteger(id))) fail(400, 'invalid', 'Món không ăn chưa đúng', 'avoid');
  const known = await query('SELECT id FROM foods WHERE id = ANY($1::bigint[]) AND (household_id IS NULL OR household_id = $2)', [avoid, household.id]);
  const taste = (typeof body?.taste === 'string' ? body.taste : '').normalize('NFC').replace(/\s+/g, ' ').trim();
  if ([...taste].length > 200) fail(400, 'invalid', 'Ý thích dài tối đa 200 ký tự', 'taste');
  await query(
    `INSERT INTO eating_prefs (user_id, allergies, diet, avoid, taste) VALUES ($1, $2, $3, $4, $5)
     ON CONFLICT (user_id) DO UPDATE SET allergies = EXCLUDED.allergies, diet = EXCLUDED.diet, avoid = EXCLUDED.avoid, taste = EXCLUDED.taste, updated_at = now()`,
    [user.id, allergies, diet, known.map((r) => r.id), taste],
  );
}

/** Danh mục có sẵn nhóm thức ăn của từng món, cho luật ăn uống. */
export function groupedFoods({ categories, foods }) {
  const names = new Map(categories.map((c) => [c.id, c.name]));
  return new Map(foods.map((f) => [f.id, { ...f, groups: groupsOf(f, names.get(f.categoryId)) }]));
}

/** Những công thức có người trong nhà không ăn được, để app cảnh báo. */
export function conflicts(eaters, { catalog, recipes, library }) {
  if (!eaters.some((e) => e.allergies.length || e.diet || e.avoid.length)) return [];
  const foods = groupedFoods(catalog);
  return [...recipes, ...library].flatMap((r) => conflictsOf(r, eaters, foods).map((c) => ({ recipeId: r.id, ...c })));
}

/** Người ăn lần này: app gửi mã thành viên; không gửi thì tính cả nhà. */
export function readEaters(body, eaters) {
  if (body?.eaters === undefined) return eaters;
  if (!Array.isArray(body.eaters)) fail(400, 'invalid', 'Chọn người ăn', 'eaters');
  return eaters.filter((e) => body.eaters.includes(e.userId));
}
