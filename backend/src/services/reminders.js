// Nhắc hết hạn (FR-09): điện thoại tới giờ thì hỏi, máy chủ giữ luật mỗi người một lần mỗi ngày (BR-11).
import { one, query, tx } from '../db/index.js';
import { today } from '../rules/expiry.js';
import { reminderOf } from '../rules/reminder.js';

/** Lời nhắc hôm nay cho người này; null khi không có gì để nhắc hoặc hôm nay đã nhắc rồi, kể cả trên điện thoại khác. */
export async function take(user, household) {
  const on = today();
  return tx(async () => {
    const items = await query(
      `SELECT f.name, i.expires_on AS "expiresOn", i.id, 0 AS cooked FROM fridge_items i JOIN foods f ON f.id = i.food_id WHERE i.household_id = $1 AND i.expires_on IS NOT NULL
        UNION ALL SELECT l.name, l.expires_on, l.id, 1 FROM leftovers l WHERE l.household_id = $1 ORDER BY cooked, id`, // món thừa cũng được nhắc (BR-12)
      [household.id],
    );
    const reminder = reminderOf(items, household.warn_days, on);
    if (!reminder) return null;
    const first = await one(
      "INSERT INTO notifications (user_id, kind, for_date, body) VALUES ($1, 'expiry', $2, $3) ON CONFLICT (user_id, kind, for_date) DO NOTHING RETURNING id",
      [user.id, on, `${reminder.title}\n${reminder.body}`],
    );
    return first && reminder;
  });
}
