// Gia đình (FR-02, BR-06): tạo, mời, chấp nhận, xóa thành viên.
import { one, query, tx } from '../db/index.js';
import { fail } from '../lib/errors.js';
import { readEmail, readId, readInt, readText } from '../lib/input.js';
import { notify } from './devices.js';

const MAX_PENDING = 20;
const isUnique = (e) => e.code === '23505';

/** Gia đình của người này, hoặc null. */
export const householdOf = (userId) =>
  one('SELECT h.* FROM household_members m JOIN households h ON h.id = m.household_id WHERE m.user_id = $1', [userId]);

/** Mọi thứ app cần để biết đang ở màn nào: tôi là ai, ở nhà nào, có lời mời nào. */
export async function snapshot(user) {
  const h = await householdOf(user.id);
  const me = { id: user.id, name: user.name, email: user.email, isAdmin: user.system_role === 'admin' };
  if (!h) {
    const invites = await query(
      `SELECT i.id, h.name AS "householdName", COALESCE(u.name, o.name) AS "invitedBy"
         FROM household_invites i
         JOIN households h ON h.id = i.household_id
         JOIN users o ON o.id = h.owner_id
         LEFT JOIN users u ON u.id = i.invited_by
        WHERE lower(i.email) = lower($1) AND i.status = 'pending' ORDER BY i.created_at DESC, i.id DESC`,
      [user.email],
    );
    return { me, household: null, invites };
  }
  const members = await query(
    `SELECT u.id, u.name, u.email, (u.id = $2) AS "isOwner" FROM household_members m JOIN users u ON u.id = m.user_id
      WHERE m.household_id = $1 ORDER BY (u.id = $2) DESC, m.joined_at, u.id`,
    [h.id, h.owner_id],
  );
  const pending = await query("SELECT id, email FROM household_invites WHERE household_id = $1 AND status = 'pending' ORDER BY created_at, id", [h.id]);
  return { me, household: { id: h.id, name: h.name, isOwner: h.owner_id === user.id, warnDays: h.warn_days, members, pending }, invites: [] };
}

const alreadyIn = () => fail(409, 'in_household', 'Bạn đang ở trong một gia đình rồi. Mỗi người chỉ ở một gia đình.');

export async function createHousehold(user, body) {
  const name = readText(body, 'name', { max: 50, empty: 'Đặt tên cho gia đình' });
  try {
    await tx(async () => {
      const h = await one('INSERT INTO households (name, owner_id) VALUES ($1, $2) RETURNING id', [name, user.id]);
      await query('INSERT INTO household_members (user_id, household_id) VALUES ($1, $2)', [user.id, h.id]);
    });
  } catch (e) {
    if (isUnique(e)) alreadyIn();
    throw e;
  }
}

export function mustOwn(user, household) {
  if (household.owner_id !== user.id) fail(403, 'not_owner', 'Chỉ chủ hộ làm được việc này');
}

/** BR-04: còn từ 0 đến chừng này ngày là sắp hết hạn. */
export async function setWarnDays(user, household, body) {
  mustOwn(user, household);
  await query('UPDATE households SET warn_days = $2 WHERE id = $1', [household.id, readInt(body, 'warnDays', 1, 14, 'Chọn từ 1 đến 14 ngày')]);
}

export async function invite(user, household, body) {
  mustOwn(user, household);
  const email = readEmail(body);
  const inside = await one('SELECT 1 FROM household_members m JOIN users u ON u.id = m.user_id WHERE m.household_id = $1 AND lower(u.email) = $2', [household.id, email]);
  if (inside) fail(409, 'already_member', 'Người này đã ở trong gia đình', 'email');
  const { n } = await one("SELECT count(*) AS n FROM household_invites WHERE household_id = $1 AND status = 'pending'", [household.id]);
  if (n >= MAX_PENDING) fail(409, 'too_many', `Đang có ${MAX_PENDING} lời mời chờ. Hủy bớt rồi mời tiếp nhé.`, 'email');
  try {
    await query('INSERT INTO household_invites (household_id, email, invited_by) VALUES ($1, $2, $3)', [household.id, email, user.id]);
  } catch (e) {
    if (isUnique(e)) fail(409, 'already_invited', 'Bạn đã mời email này, đang chờ chấp nhận', 'email');
    throw e;
  }
  // Người đang ở nhà khác thì app chưa cho xem lời mời, nên không báo.
  const invited = await one('SELECT id FROM users u WHERE lower(email) = $1 AND NOT EXISTS (SELECT 1 FROM household_members m WHERE m.user_id = u.id)', [email]);
  if (invited) notify(invited.id, { title: `${user.name} mời bạn vào gia đình`, body: `Mở app để vào ${household.name}.`, data: { type: 'invite' } });
}

const inviteGone = () => fail(404, 'invite_gone', 'Lời mời này không còn nữa');

export async function cancelInvite(user, household, inviteId) {
  mustOwn(user, household);
  const row = await one(
    "UPDATE household_invites SET status = 'cancelled', decided_at = now() WHERE id = $1 AND household_id = $2 AND status = 'pending' RETURNING id",
    [readId(inviteId), household.id],
  );
  if (!row) inviteGone();
}

/** Chỉ người có đúng email được mời mới trả lời được, và chỉ một lần. */
const decide = (user, inviteId, status) =>
  one("UPDATE household_invites SET status = $3, decided_at = now() WHERE id = $1 AND lower(email) = lower($2) AND status = 'pending' RETURNING household_id", [readId(inviteId), user.email, status]);

export async function acceptInvite(user, inviteId) {
  try {
    await tx(async () => {
      const row = await decide(user, inviteId, 'accepted');
      if (!row) inviteGone();
      await query('INSERT INTO household_members (user_id, household_id) VALUES ($1, $2)', [user.id, row.household_id]);
    });
  } catch (e) {
    if (isUnique(e)) alreadyIn(); // giao dịch đã trả lại, lời mời vẫn còn
    throw e;
  }
}

export async function declineInvite(user, inviteId) {
  if (!(await decide(user, inviteId, 'declined'))) inviteGone();
}

export async function removeMember(user, household, memberId) {
  mustOwn(user, household);
  const id = readId(memberId);
  if (id === household.owner_id) fail(409, 'is_owner', 'Không xóa được chủ hộ');
  await tx(async () => {
    const row = await one('DELETE FROM household_members WHERE user_id = $1 AND household_id = $2 RETURNING user_id', [id, household.id]);
    if (!row) fail(404, 'not_found', 'Người này không còn trong gia đình');
    // Món đang giao cho người này thành chưa giao, kẻo ai cũng tưởng có người mua rồi.
    await query('UPDATE shopping_items SET assigned_to = NULL WHERE assigned_to = $1 AND bought_at IS NULL AND list_id IN (SELECT id FROM shopping_lists WHERE household_id = $2)', [id, household.id]);
  });
}
