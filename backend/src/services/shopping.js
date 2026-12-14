// Danh sách mua (FR-03, FR-05, BR-02, BR-07, BR-13).
import { one, query, tx } from '../db/index.js';
import { ApiError, fail } from '../lib/errors.js';
import { readChoice, readDate, readId, readInt, readKey, readQuantity, readText } from '../lib/input.js';
import { daysBetween, isDate, today } from '../rules/expiry.js';
import { convert, round3 } from '../rules/units.js';
import { notify } from './devices.js';
import { readExpiry, readFood, readPlace, readUnit, remember } from './fridge.js';
import { mustOwn } from './households.js';
import { once } from './once.js';

export const MAX_ITEMS = 200;
const MAX_MARKS = 100;
const MAX_SPAN = 14;
const MAX_CLOSED = 50;
/** Số tên món kể ra trong thông báo giao món. */
const MAX_NAMES = 6;
const MAX_PRICE = 1_000_000_000;
/** App cho hoàn tác trong 10 giây; máy chủ chờ lâu hơn để mạng chậm vẫn kịp. */
const UNDO_WINDOW = '2 minutes';

/** Danh sách đang dùng đứng trước, rồi tới các danh sách đã đóng gần đây nhất. `location` trống là món không còn trong tủ. */
export const allLists = (household) =>
  query(
    `SELECT l.id, l.name, l.starts_on AS "startsOn", l.ends_on AS "endsOn", l.status, l.from_plan AS "fromPlan",
        COALESCE((SELECT json_agg(json_build_object('id', i.id, 'foodId', i.food_id, 'quantity', i.quantity, 'unitId', i.unit_id, 'version', i.version, 'assignedTo', i.assigned_to,
            'bought', CASE WHEN i.bought_at IS NOT NULL THEN json_build_object('key', i.bought_key, 'by', i.bought_by, 'quantity', i.bought_quantity, 'price', i.price,
              'location', x.location, 'expiresOn', x.expires_on, 'estimated', x.expiry_source IS NOT DISTINCT FROM 'estimated') END) ORDER BY i.id)
          FROM shopping_items i LEFT JOIN fridge_items x ON x.shopping_item_id = i.id WHERE i.list_id = l.id), '[]') AS items
       FROM shopping_lists l
      WHERE l.household_id = $1 AND l.deleted_at IS NULL
        AND (l.closed_at IS NULL OR l.id IN (SELECT c.id FROM shopping_lists c WHERE c.household_id = $1 AND c.closed_at IS NOT NULL ORDER BY c.closed_at DESC, c.id DESC LIMIT ${MAX_CLOSED}))
      ORDER BY l.closed_at DESC NULLS FIRST, l.status = 'draft', l.starts_on, l.id`,
    [household.id],
  );

// ---------- Cả danh sách ----------

export const readName = (body) => readText(body, 'name', { max: 80, empty: 'Nhập tên danh sách' });

/** Khóa danh sách để các thay đổi trên nó lần lượt vào. Hoàn thành hoặc đã hủy thì không sửa được nữa (BR-07). */
async function openList(household, id, statuses = ['draft', 'shopping']) {
  const list = await one('SELECT * FROM shopping_lists WHERE id = $1 AND household_id = $2 AND deleted_at IS NULL FOR UPDATE', [readId(id), household.id]);
  if (!list) fail(404, 'list_gone', 'Danh sách này không còn nữa, có người vừa xóa rồi');
  if (list.closed_at) fail(409, 'list_closed', `Danh sách ${list.status === 'done' ? 'đã hoàn thành' : 'đã hủy'} nên không sửa được nữa`);
  if (!statuses.includes(list.status)) fail(409, 'wrong_status', list.status === 'draft' ? 'Danh sách này chưa bắt đầu mua' : 'Danh sách này đang mua rồi');
  return list;
}

export function readSpan(body) {
  const startsOn = readDate(body, 'startsOn', 'Ngày bắt đầu chưa đúng');
  const endsOn = readDate(body, 'endsOn', 'Ngày kết thúc chưa đúng');
  const span = daysBetween(startsOn, endsOn);
  if (span < 0) fail(400, 'invalid', 'Ngày kết thúc phải từ ngày bắt đầu trở đi', 'endsOn');
  if (span >= MAX_SPAN) fail(400, 'invalid', `Mỗi danh sách dài tối đa ${MAX_SPAN} ngày`, 'endsOn');
  return { startsOn, endsOn };
}

/** Trả về mã danh sách mới; gửi lại cùng một mã lần gửi thì nhận lại đúng danh sách đó. */
export async function create(user, household, body) {
  const key = readKey(body, 'requestId');
  const name = readName(body);
  const { startsOn, endsOn } = readSpan(body);
  return tx(() => once(household, key, async () => (await one(
    'INSERT INTO shopping_lists (household_id, name, starts_on, ends_on, created_by) VALUES ($1, $2, $3, $4, $5) RETURNING id',
    [household.id, name, startsOn, endsOn, user.id],
  )).id));
}

export async function rename(household, { id }, body) {
  const name = readName(body);
  await tx(async () => {
    const list = await openList(household, id);
    await query('UPDATE shopping_lists SET name = $2 WHERE id = $1', [list.id, name]);
  });
}

/** BR-07: Nháp → Đang mua → Hoàn thành; Nháp và Đang mua hủy được. */
const COMES_FROM = { shopping: ['draft'], done: ['shopping'], cancelled: ['draft', 'shopping'] };

export async function setStatus(household, { id }, body) {
  const status = readChoice(body, 'status', Object.keys(COMES_FROM), 'Trạng thái chưa đúng');
  await tx(async () => {
    const now = await one('SELECT status FROM shopping_lists WHERE id = $1 AND household_id = $2 AND deleted_at IS NULL FOR UPDATE', [readId(id), household.id]);
    if (now?.status === status) return; // gửi lại, hoặc người khác vừa bấm trước
    const list = await openList(household, id, COMES_FROM[status]);
    if (status === 'shopping' && !(await one('SELECT id FROM shopping_items WHERE list_id = $1 LIMIT 1', [list.id]))) fail(400, 'empty', 'Thêm ít nhất một món rồi bắt đầu mua');
    await query('UPDATE shopping_lists SET status = $2, closed_at = CASE WHEN $3 THEN now() END WHERE id = $1', [list.id, status, status !== 'shopping']);
  });
}

/** Chỉ xóa được danh sách nháp: danh sách đang mua có thể đã có món vào tủ, muốn bỏ thì hủy. */
export async function remove(household, { id }) {
  await tx(async () => {
    await query("DELETE FROM shopping_lists WHERE household_id = $1 AND deleted_at < now() - INTERVAL '1 day'", [household.id]);
    const gone = await one('SELECT id FROM shopping_lists WHERE id = $1 AND household_id = $2 AND deleted_at IS NOT NULL', [readId(id), household.id]);
    if (gone) return; // gửi lại
    const list = await openList(household, id, ['draft']);
    await query('UPDATE shopping_lists SET deleted_at = now() WHERE id = $1', [list.id]);
  });
}

export async function restore(household, { id }) {
  const back = await one(
    `UPDATE shopping_lists SET deleted_at = NULL WHERE id = $1 AND household_id = $2 AND (deleted_at IS NULL OR deleted_at > now() - INTERVAL '${UNDO_WINDOW}') RETURNING id`,
    [readId(id), household.id],
  );
  if (!back) fail(404, 'undo_gone', 'Không hoàn tác được nữa');
}

// ---------- Từng dòng ----------

const conversionsOf = (foodId) => query('SELECT unit_id AS "unitId", kind, factor FROM food_conversions WHERE food_id = $1', [foodId]);
const unitOf = (id) => one('SELECT * FROM units WHERE id = $1', [id]);

/** BR-02: món đã ghi mà chưa mua thì cộng vào dòng đó nếu quy đổi được, không thì thành dòng riêng. */
export async function addItems(household, { id }, body) {
  const key = readKey(body, 'requestId');
  const lines = Array.isArray(body?.items) ? body.items : [];
  if (!lines.length) fail(400, 'invalid', 'Chọn ít nhất một món', 'items');
  if (lines.length > MAX_ITEMS) fail(400, 'invalid', `Mỗi danh sách tối đa ${MAX_ITEMS} món`, 'items');
  await tx(() => once(household, key, async () => {
    const list = await openList(household, id);
    for (const line of lines) {
      const food = await readFood(household, line, 'thêm');
      const quantity = readQuantity(line);
      const unit = await readUnit(line, food.unit_id);
      const waiting = await query('SELECT i.id, i.quantity, i.unit_id FROM shopping_items i WHERE i.list_id = $1 AND i.food_id = $2 AND i.bought_at IS NULL ORDER BY i.unit_id = $3 DESC, i.id', [list.id, food.id, unit.id]);
      const conversions = await conversionsOf(food.id);
      let merged = false;
      for (const old of waiting) {
        const more = convert(quantity, unit, await unitOf(old.unit_id), conversions);
        if (!more) continue;
        await query('UPDATE shopping_items SET quantity = $2, version = version + 1 WHERE id = $1', [old.id, readQuantity({ quantity: old.quantity + more })]);
        merged = true;
        break;
      }
      if (!merged) await query('INSERT INTO shopping_items (list_id, food_id, quantity, unit_id) VALUES ($1, $2, $3, $4)', [list.id, food.id, quantity, unit.id]);
    }
    const { n } = await one('SELECT count(*) AS n FROM shopping_items WHERE list_id = $1', [list.id]);
    if (n > MAX_ITEMS) fail(400, 'too_many', `Mỗi danh sách tối đa ${MAX_ITEMS} món`);
  }));
}

const lockLine = (list, itemId) => one('SELECT * FROM shopping_items WHERE id = $1 AND list_id = $2 FOR UPDATE', [readId(itemId), list.id]);
const lineBought = () => fail(409, 'line_bought', 'Món này vừa được đánh dấu đã mua');

export async function updateItem(household, { id, itemId }, body) {
  const quantity = readQuantity(body);
  await tx(async () => {
    const list = await openList(household, id);
    const old = await lockLine(list, itemId);
    if (!old) fail(404, 'line_gone', 'Món này không còn trong danh sách, có người vừa bỏ ra rồi');
    if (old.bought_at) lineBought();
    const unit = await readUnit(body, old.unit_id);
    if (old.version !== body.version) {
      if (old.quantity === quantity && old.unit_id === unit.id) return; // gửi lại lần đã lưu
      fail(409, 'changed', 'Món này vừa được sửa ở máy khác. Đây là số mới, bạn xem lại nhé.');
    }
    await query('UPDATE shopping_items SET quantity = $2, unit_id = $3, version = version + 1 WHERE id = $1', [old.id, quantity, unit.id]);
  });
}

export async function removeItem(household, { id, itemId }) {
  await tx(async () => {
    const list = await openList(household, id);
    const old = await lockLine(list, itemId);
    if (!old) return; // gửi lại, hoặc người khác vừa bỏ ra
    if (old.bought_at) lineBought();
    await query('DELETE FROM shopping_items WHERE id = $1', [old.id]);
  });
}

/** Chủ hộ giao từng món cho người mua; `userId` trống là không giao ai. Món vừa bị bỏ ra hay đã mua thì bỏ qua. */
export async function assign(user, household, { id }, body) {
  mustOwn(user, household);
  const lines = Array.isArray(body?.items) ? body.items : [];
  if (!lines.length || lines.length > MAX_ITEMS) fail(400, 'invalid', 'Chọn ít nhất một món', 'items');
  const members = new Set((await query('SELECT user_id AS id FROM household_members WHERE household_id = $1', [household.id])).map((m) => m.id));
  if (lines.some((l) => l?.userId != null && !members.has(l.userId))) fail(409, 'member_gone', 'Có người không còn trong gia đình. Bạn xem lại rồi lưu tiếp nhé.');
  const given = new Map(); // người mới được giao → tên các món
  const list = await tx(async () => {
    const list = await openList(household, id);
    for (const l of lines) {
      const food = await one(
        `UPDATE shopping_items i SET assigned_to = $3 FROM foods f
          WHERE i.id = $1 AND i.list_id = $2 AND i.bought_at IS NULL AND i.assigned_to IS DISTINCT FROM $3 AND f.id = i.food_id RETURNING f.name`,
        [readId(l?.itemId), list.id, l.userId ?? null],
      );
      if (food && l.userId != null && l.userId !== user.id) given.set(l.userId, [...(given.get(l.userId) ?? []), food.name]);
    }
    return list;
  });
  // Lưu xong mới báo, và không bắt chủ hộ chờ.
  for (const [userId, names] of given) {
    notify(userId, {
      title: `${user.name} giao bạn mua ${names.length} món`,
      body: `${names.slice(0, MAX_NAMES).join(', ')}${names.length > MAX_NAMES ? ` và ${names.length - MAX_NAMES} món khác` : ''} · ${list.name}`,
      data: { type: 'assigned', householdId: String(household.id), listId: String(list.id) },
    });
  }
}

// ---------- Đánh dấu đã mua ----------

/**
 * Điện thoại xếp hàng các việc đánh dấu rồi gửi cả loạt, có thể rất lâu sau khi bấm (NFR-05).
 * Mỗi việc là một giao dịch riêng: việc bị từ chối không kéo theo các việc khác, và gửi lại thì không làm hai lần.
 */
export async function applyMarks(user, household, body) {
  const marks = Array.isArray(body?.marks) ? body.marks : [];
  if (!marks.length || marks.length > MAX_MARKS) fail(400, 'invalid', `Mỗi lần gửi từ 1 đến ${MAX_MARKS} việc`, 'marks');
  const results = [];
  for (const mark of marks) {
    try {
      await tx(() => once(household, readKey(mark, 'requestId'), () => apply(user, household, mark)));
      results.push({ error: null });
    } catch (e) {
      if (!(e instanceof ApiError)) throw e;
      results.push({ error: { code: e.code, message: e.message } });
    }
  }
  return results;
}

const ACTIONS = { buy, edit, unbuy };

async function apply(user, household, mark) {
  const run = ACTIONS[readChoice(mark, 'action', Object.keys(ACTIONS), 'Việc này chưa đúng')];
  const key = readKey(mark, 'key');
  const where = await one('SELECT list_id FROM shopping_items WHERE id = $1', [readId(mark.itemId)]);
  const list = where && (await openList(household, where.list_id, ['shopping']));
  const item = list && (await lockLine(list, mark.itemId));
  if (!item) fail(404, 'line_gone', 'Món này không còn trong danh sách');
  await run({ user, household, list, item, key, mark, mine: item.bought_key === key });
}

const fridgeRow = (item) => one('SELECT * FROM fridge_items WHERE shopping_item_id = $1 FOR UPDATE', [item.id]);

async function boughtByOther(item) {
  const who = await one('SELECT name FROM users WHERE id = $1', [item.bought_by]);
  fail(409, 'already_bought', `${who?.name ?? 'Người khác'} đã đánh dấu trước rồi, tủ chỉ cộng một lần`);
}

const readPrice = (mark) => (mark.price == null ? null : readInt(mark, 'price', 0, MAX_PRICE, 'Giá chưa đúng'));

/** Ngày bấm trên điện thoại. Đồng hồ điện thoại sai thì lấy hôm nay. */
const readDay = (list, mark) => (isDate(mark.day) && mark.day <= today() && mark.day >= today(list.created_at) ? mark.day : today());

/** FR-05: món vào tủ thành một dòng riêng, nối với dòng trong danh sách để bỏ đánh dấu được. */
async function buy({ user, household, list, item, key, mark, mine }) {
  if (mine) return;
  if (item.bought_at) await boughtByOther(item);
  const quantity = readQuantity(mark);
  const location = readPlace(mark);
  const [expiresOn, source] = readExpiry(mark);
  const price = readPrice(mark);
  await query(
    `INSERT INTO fridge_items (household_id, food_id, quantity, unit_id, location, stored_on, expires_on, expiry_source, shopping_item_id, added_by)
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)`,
    [household.id, item.food_id, quantity, item.unit_id, location, readDay(list, mark), expiresOn, source, item.id, user.id],
  );
  await query('UPDATE shopping_items SET bought_quantity = $2, price = $3, bought_key = $4, bought_by = $5, bought_at = now(), version = version + 1 WHERE id = $1', [item.id, quantity, price, key, user.id]);
  await remember(household, item.food_id, quantity, item.unit_id, location);
}

/** Lượng tính theo đơn vị của danh sách, đổi sang đơn vị đang ghi trong tủ. Null khi không quy đổi được. */
const inFridgeUnit = async (quantity, item, row) => convert(quantity, await unitOf(item.unit_id), await unitOf(row.unit_id), await conversionsOf(item.food_id));

/** Ghi lại lần mua: tủ chỉ thêm bớt phần chênh lệch, nên phần đã dùng không quay lại. Món đã lấy hết khỏi tủ thì để yên. */
async function edit({ household, list, item, mark, mine }) {
  if (!mine) item.bought_at ? await boughtByOther(item) : fail(409, 'not_bought', 'Món này vừa được bỏ đánh dấu ở máy khác');
  const quantity = readQuantity(mark);
  const price = readPrice(mark);
  const row = await fridgeRow(item);
  if (row) {
    // Máy gửi lên tưởng món đã lấy hết khỏi tủ: vẫn sửa số trong tủ, giữ nguyên nơi cất và hạn.
    const unseen = mark.location == null;
    const location = unseen ? row.location : readPlace(mark);
    const [expiresOn, source] = unseen ? [row.expires_on, row.expiry_source] : readExpiry(mark);
    const diff = round3(quantity - item.bought_quantity);
    const change = diff && (await inFridgeUnit(Math.abs(diff), item, row));
    const left = round3(row.quantity + Math.sign(diff) * (change ?? 0));
    if (left > 0) {
      await query(
        'UPDATE fridge_items SET quantity = $2, location = $3, expires_on = $4, expiry_source = $5, stored_on = $6, version = version + 1 WHERE id = $1',
        [row.id, left, location, expiresOn, source, row.location === location ? row.stored_on : readDay(list, mark)],
      );
    } else await query('DELETE FROM fridge_items WHERE id = $1', [row.id]);
    await query('UPDATE household_usuals SET quantity = $3, unit_id = $4, location = $5 WHERE household_id = $1 AND food_id = $2', [household.id, item.food_id, quantity, item.unit_id, location]);
  }
  await query('UPDATE shopping_items SET bought_quantity = $2, price = $3, version = version + 1 WHERE id = $1', [item.id, quantity, price]);
}

/** BR-13: trừ đúng lượng đã cộng; đã dùng bớt thì chỉ trừ phần còn lại, tủ không bao giờ âm. */
async function unbuy({ household, item, mine }) {
  if (!mine) return; // lần đánh dấu này đã bị bỏ, hoặc chưa từng được ghi
  const row = await fridgeRow(item);
  if (row) {
    const added = await inFridgeUnit(item.bought_quantity, item, row);
    const left = added === null ? 0 : round3(row.quantity - added);
    if (left > 0) await query('UPDATE fridge_items SET quantity = $2, shopping_item_id = NULL, version = version + 1 WHERE id = $1', [row.id, left]);
    else await query('DELETE FROM fridge_items WHERE id = $1', [row.id]);
  }
  // Phần đã lấy ra khỏi tủ: giữ nguyên lịch sử, nhưng không cho hoàn tác lần lấy ra kẻo món chưa mua lại hiện trong tủ.
  await query("UPDATE stock_history SET taken = NULL WHERE household_id = $1 AND (taken->>'shopping_item_id')::bigint = $2", [household.id, item.id]);
  await query('UPDATE shopping_items SET bought_quantity = NULL, price = NULL, bought_key = NULL, bought_by = NULL, bought_at = NULL, version = version + 1 WHERE id = $1', [item.id]);
  await query('DELETE FROM household_usuals WHERE household_id = $1 AND food_id = $2 AND times <= 1', [household.id, item.food_id]);
  await query('UPDATE household_usuals SET times = times - 1 WHERE household_id = $1 AND food_id = $2', [household.id, item.food_id]);
}
