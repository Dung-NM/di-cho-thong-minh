// Món đã nấu còn thừa (FR-25): tính theo phần ăn, có nhắc hạn, không bao giờ tính là nguyên liệu (BR-12).
import { one, query, tx } from '../db/index.js';
import { fail } from '../lib/errors.js';
import { readBool, readChoice, readDate, readId, readInt } from '../lib/input.js';
import { addDays, today, usableOn } from '../rules/expiry.js';
import { LEFTOVER_DAYS } from '../rules/cooking.js';

const UNDO_WINDOW = '2 minutes';

export const allLeftovers = (household) =>
  query(
    `SELECT id, name, servings, location, stored_on AS "storedOn", expires_on AS "expiresOn", expiry_source = 'estimated' AS estimated, version
       FROM leftovers WHERE household_id = $1 ORDER BY expires_on, id`,
    [household.id],
  );

const readServings = (body) => readInt(body, 'servings', 1, 100, 'Số phần từ 1 đến 100');

/** Phần thừa của một món: bao nhiêu, cất đâu, tới bao giờ. Không ghi hạn thì lấy theo nơi cất. */
export function readLeftover(body) {
  const servings = readServings(body);
  const location = readChoice(body, 'location', Object.keys(LEFTOVER_DAYS), 'Chọn ngăn mát hoặc ngăn đá');
  if (body.expiresOn == null) return { servings, location, expiresOn: addDays(today(), LEFTOVER_DAYS[location]), source: 'estimated' };
  return { servings, location, expiresOn: readDate(body, 'expiresOn', 'Hạn dùng chưa đúng'), source: readBool(body, 'estimated') ? 'estimated' : 'user' };
}

export const insertLeftover = (user, household, name, l, cookedId = null) =>
  query(
    `INSERT INTO leftovers (household_id, cooked_id, name, servings, location, stored_on, expires_on, expiry_source, added_by) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
    [household.id, cookedId, name, l.servings, l.location, today(), l.expiresOn, l.source, user.id],
  );

async function lock(household, id, body) {
  const old = await one('SELECT * FROM leftovers WHERE id = $1 AND household_id = $2 FOR UPDATE', [readId(id), household.id]);
  if (!old) fail(404, 'item_gone', 'Món này không còn trong tủ, có người vừa lấy ra rồi');
  if (old.version !== body.version) fail(409, 'changed', 'Món này vừa được sửa ở máy khác. Đây là số mới, bạn xem lại nhé.');
  return old;
}

export async function updateLeftover(household, { id }, body) {
  const l = readLeftover(body);
  await tx(async () => {
    const old = await lock(household, id, body);
    await query('UPDATE leftovers SET servings = $2, location = $3, stored_on = $4, expires_on = $5, expiry_source = $6, version = version + 1 WHERE id = $1', [
      old.id, l.servings, l.location, old.location === l.location ? old.stored_on : today(), l.expiresOn, l.source,
    ]);
  });
}

/** Ăn hoặc bỏ đi `servings` phần; trả về mã để hoàn tác. */
export async function takeLeftover(user, household, id, body) {
  const reason = readChoice(body, 'reason', ['used', 'discarded'], 'Chọn đã dùng hoặc bỏ đi');
  const servings = readServings(body);
  return tx(async () => {
    const old = await lock(household, id, body);
    if (servings > old.servings) fail(400, 'invalid', `Chỉ còn ${old.servings} phần`, 'servings');
    const { id: undoId } = await one(
      `INSERT INTO leftover_history (household_id, name, servings, reason, expired, user_id, taken)
       SELECT household_id, name, $2, $3, $4, $5, to_jsonb(l) FROM leftovers l WHERE id = $1 RETURNING id`,
      [old.id, servings, reason, !usableOn(old.expires_on, today()), user.id],
    );
    if (servings === old.servings) await query('DELETE FROM leftovers WHERE id = $1', [old.id]);
    else await query('UPDATE leftovers SET servings = servings - $2, version = version + 1 WHERE id = $1', [old.id, servings]);
    return { undoId };
  });
}

export async function undoLeftover(household, { id }) {
  await tx(async () => {
    const h = await one(`DELETE FROM leftover_history WHERE id = $1 AND household_id = $2 AND happened_at > now() - INTERVAL '${UNDO_WINDOW}' RETURNING servings, taken`, [readId(id), household.id]);
    if (!h) fail(404, 'undo_gone', 'Không hoàn tác được nữa');
    const still = await one('UPDATE leftovers SET servings = servings + $2, version = version + 1 WHERE id = $1 RETURNING id', [h.taken.id, h.servings]);
    if (!still) await query('INSERT INTO leftovers OVERRIDING SYSTEM VALUE SELECT * FROM jsonb_populate_record(NULL::leftovers, $1::jsonb)', [JSON.stringify({ ...h.taken, servings: h.servings })]);
  });
}
