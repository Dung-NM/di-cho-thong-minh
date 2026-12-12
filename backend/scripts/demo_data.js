// Dữ liệu mẫu để demo: một gia đình hai người, ngày tháng tính theo hôm nay.
// Đi qua đúng các đường dẫn app dùng, nên dữ liệu mẫu luôn hợp lệ như người dùng tự nhập.
import { one, query } from '../src/db/index.js';
import { mailer } from '../src/lib/mailer.js';
import { addDays, today } from '../src/rules/expiry.js';

export const PASSWORD = 'matkhau123';
export const ACCOUNTS = [
  { name: 'Lan', email: 'lan@example.com', about: 'chủ hộ, kiêm quản trị danh mục' },
  { name: 'Minh', email: 'minh@example.com', about: 'thành viên' },
];

/** Hai nhà khác, để có số liệu "nhà đang nấu" của các công thức có sẵn. */
const NEIGHBOURS = [
  { name: 'Hoa', email: 'hoa@example.com', home: 'Nhà Hoa', cooks: ['Thịt kho trứng', 'Phở bò', 'Canh mồng tơi nấu tôm', 'Rau muống luộc'] },
  { name: 'Tùng', email: 'tung@example.com', home: 'Nhà Tùng', cooks: ['Phở bò', 'Thịt kho trứng', 'Canh trứng cà chua'] },
];
const FAVOURITES = ['Thịt kho trứng', 'Canh chua cá lóc'];

/** [món, số lượng, số ngày nữa hết hạn]; không ghi ngày thì để app tự gợi ý. */
const FRIDGE = [
  ['Đậu phụ', 3, 0], ['Rau muống', 1, 1], ['Thịt bò thăn', 400, 2], ['Cà chua', 500, 3], ['Sữa tươi không đường', 2, 5],
  ['Trứng gà', 10], ['Cà rốt', 3], ['Hành lá', 50], ['Hành tây', 4], ['Tỏi', 3], ['Khoai tây', 600], ['Tôm sú', 300], ['Ớt', 50],
  ['Gạo ST25', 5], ['Nước mắm', 1], ['Dầu ăn', 1], ['Đường', 1], ['Muối i-ốt', 1],
];

/** Mua tuần trước, đã xong: [món, số lượng, giá]. */
const BOUGHT = [['Cam sành', 1, 45_000], ['Thịt ba chỉ', 500, 85_000], ['Chuối', 1, 30_000]];

/** Đang mua dở: hai món đầu đã có trong giỏ. */
const SHOPPING = [['Cải ngọt', 2, 20_000], ['Táo', 1, 60_000], ['Cá lóc', 700], ['Nấm rơm', 200], ['Gừng', 100], ['Bánh phở khô', 2]];

/** Lần lượt: tên, loại món, số người, nguyên liệu, cách nấu, các bữa [mấy ngày nữa, bữa, số người]. */
const RECIPES = [
  ['Thịt bò xào hành tây', 'main', 4, [['Thịt bò thăn', 400, 'g'], ['Hành tây', 2, 'củ'], ['Tỏi', 1, 'củ'], ['Hành lá', 20, 'g']],
    ['Thái thịt bò mỏng ngang thớ, ướp nước mắm và tỏi băm 15 phút.', 'Xào thịt trên lửa lớn khoảng 2 phút cho tái rồi trút ra đĩa.', 'Xào hành tây 3 phút, cho thịt vào đảo đều.', 'Rắc hành lá, tắt bếp.'],
    [[0, 'dinner', 4]]],
  ['Đậu phụ sốt cà chua', 'main', 4, [['Đậu phụ', 3, 'miếng'], ['Cà chua', 300, 'g'], ['Hành lá', 20, 'g']],
    ['Cắt đậu miếng vuông, rán vàng các mặt.', 'Xào cà chua với chút muối cho nhừ thành sốt.', 'Cho đậu vào, đun lửa nhỏ 5 phút.', 'Rắc hành lá rồi dọn ra.'],
    [[0, 'lunch', 4], [4, 'dinner', 4]]],
  ['Rau muống xào tỏi', 'vegetable', 4, [['Rau muống', 1, 'bó'], ['Tỏi', 1, 'củ']],
    ['Nhặt và rửa rau, để ráo.', 'Phi thơm nửa chỗ tỏi băm.', 'Xào rau trên lửa lớn 2 đến 3 phút, nêm nước mắm.', 'Cho nốt tỏi, đảo đều rồi tắt bếp.'],
    [[0, 'dinner', 4], [3, 'lunch', 4]]],
  ['Trứng chiên cà chua', 'main', 2, [['Trứng gà', 3, 'quả'], ['Cà chua', 150, 'g'], ['Hành lá', 10, 'g']],
    ['Đánh tan trứng với chút muối và hành lá.', 'Xào cà chua cho mềm.', 'Đổ trứng vào, chiên lửa vừa tới khi vàng hai mặt.'],
    [[1, 'breakfast', 4]]],
  ['Canh chua cá lóc', 'soup', 4, [['Cá lóc', 700, 'g'], ['Dứa', 1, 'quả'], ['Cà chua', 200, 'g'], ['Me chua', 50, 'g'], ['Hành lá', 20, 'g']],
    ['Làm sạch cá, cắt khúc, ướp nước mắm 10 phút.', 'Đun sôi 1,5 lít nước với me, lọc bỏ hạt.', 'Cho cá vào nấu 10 phút, vớt bọt.', 'Thêm dứa và cà chua, nấu thêm 5 phút, nêm vừa ăn rồi rắc hành lá.'],
    [[1, 'dinner', 4]]],
  ['Sườn xào chua ngọt', 'main', 4, [['Sườn non', 600, 'g'], ['Cà chua', 200, 'g'], ['Tỏi', 1, 'củ'], ['Đường', 50, 'g']],
    ['Chần sườn qua nước sôi, rửa sạch.', 'Rán sườn vàng đều.', 'Làm sốt từ cà chua, đường, nước mắm và tỏi.', 'Rim sườn trong sốt 15 phút tới khi cạn và bóng.'],
    [[2, 'dinner', 6]]],
  ['Canh bí đỏ nấu tôm', 'soup', 4, [['Bí đỏ', 500, 'g'], ['Tôm sú', 200, 'g'], ['Hành lá', 10, 'g']],
    ['Bóc vỏ tôm, băm sơ.', 'Xào tôm cho săn, đổ 1 lít nước vào đun sôi.', 'Cho bí đỏ cắt miếng vào nấu 10 phút tới khi mềm.', 'Nêm vừa ăn, rắc hành lá.'],
    [[2, 'lunch', 4], [5, 'dinner', 4]]],
];

export async function seedDemo(base) {
  const call = async (method, path, token, body) => {
    const res = await fetch(base + path, {
      method,
      headers: { 'content-type': 'application/json', ...(token && { authorization: `Bearer ${token}` }) },
      body: body && JSON.stringify(body),
    });
    const { data, error } = await res.json();
    if (error) throw new Error(`Không tạo được dữ liệu mẫu (${method} ${path}): ${error.message}`);
    return data;
  };
  let n = 0;
  const key = () => `du-lieu-mau-${String(++n).padStart(4, '0')}`;
  const day = (plus) => addDays(today(), plus);

  // ---------- Hai người trong một nhà ----------
  const join = async ({ name, email }) => {
    const send = mailer.send;
    let code;
    mailer.send = async (mail) => void (code = mail.code);
    try {
      await call('POST', '/auth/register', null, { name, email, password: PASSWORD });
    } finally {
      mailer.send = send;
    }
    return (await call('POST', '/auth/verify', null, { email, password: PASSWORD, code })).token;
  };
  const lan = await join(ACCOUNTS[0]), minh = await join(ACCOUNTS[1]);
  await query("UPDATE users SET system_role = 'admin' WHERE email = $1", [ACCOUNTS[0].email]);
  await call('POST', '/household', lan, { name: 'Nhà Lan' });
  await call('POST', '/household/invites', lan, { email: ACCOUNTS[1].email });
  await call('POST', `/invites/${(await call('GET', '/me', minh)).invites[0].id}/accept`, minh);

  // ---------- Tủ lạnh ----------
  const { catalog } = await call('GET', '/household/data', lan);
  const foods = new Map(catalog.foods.map((f) => [f.name, f]));
  const units = new Map(catalog.units.map((u) => [u.name, u.id]));
  const food = (name) => foods.get(name) ?? fail(name);
  const line = ([name, quantity]) => ({ foodId: food(name).id, quantity, unitId: food(name).unitId, location: food(name).location });

  let { items } = await call('POST', '/household/fridge', lan, { requestId: key(), items: FRIDGE.map(line) });
  for (const [name, , left] of FRIDGE) {
    if (left === undefined) continue;
    const item = items.find((i) => i.foodId === food(name).id);
    await call('PUT', `/household/fridge/${item.id}`, lan, { ...item, expiresOn: day(left), estimated: false });
  }

  await call('PUT', '/household/eating', lan, { allergies: [], diet: null, avoid: [], taste: 'Ăn nhạt, ít dầu mỡ' });
  await call('PUT', '/household/eating', minh, { allergies: ['peanut'], diet: null, avoid: [food('Giá đỗ').id], taste: 'Thích món kho' });

  // ---------- Đi chợ ----------
  const buyList = async (token, name, from, to, lines) => {
    const { listId } = await call('POST', '/household/lists', lan, { requestId: key(), name, startsOn: day(from), endsOn: day(to) });
    const { lists } = await call('POST', `/household/lists/${listId}/items`, lan, { requestId: key(), items: lines.map(line) });
    await call('PUT', `/household/lists/${listId}/status`, lan, { status: 'shopping' });
    const rows = lists.find((l) => l.id === listId).items;
    const marks = lines.filter(([, , price]) => price).map(([foodName, quantity, price]) => ({
      requestId: key(), key: key(), action: 'buy', itemId: rows.find((r) => r.foodId === food(foodName).id).id,
      quantity, price, location: food(foodName).location, day: day(0), expiresOn: day(5), estimated: false,
    }));
    const { results } = await call('POST', '/household/marks', token, { marks });
    const bad = results.find((r) => r.error);
    if (bad) throw new Error(`Không tạo được dữ liệu mẫu (đánh dấu đã mua): ${bad.error.message}`);
    return listId;
  };
  const past = await buyList(minh, 'Chợ cuối tuần trước', -7, -5, BOUGHT);
  await call('PUT', `/household/lists/${past}/status`, lan, { status: 'done' });
  const now = await buyList(minh, 'Đi chợ hôm nay', 0, 0, SHOPPING);
  const people = (await call('GET', '/me', lan)).household.members;
  const { lists } = await call('GET', '/household/data', lan);
  const share = { Lan: ['Cá lóc', 'Nấm rơm'], Minh: ['Bánh phở khô'] }; // còn gừng chưa giao ai
  await call('PUT', `/household/lists/${now}/assign`, lan, {
    items: Object.entries(share).flatMap(([who, names]) => names.map((name) => ({
      itemId: lists.find((l) => l.id === now).items.find((i) => i.foodId === food(name).id).id,
      userId: people.find((p) => p.name === who).id,
    }))),
  });
  const { listId: draft } = await call('POST', '/household/lists', lan, { requestId: key(), name: 'Đồ khô tháng sau', startsOn: day(7), endsOn: day(13) });
  await call('POST', `/household/lists/${draft}/items`, lan, { requestId: key(), items: [['Gạo ST25', 10], ['Mì trứng', 5], ['Dầu ăn', 2]].map(line) });

  await pastMonths(await one('SELECT id FROM households WHERE name = $1', ['Nhà Lan']), food);

  // ---------- Bữa ăn ----------
  for (const [name, kind, servings, ingredients, steps, meals] of RECIPES) {
    const { recipeId } = await call('POST', '/household/recipes', lan, {
      requestId: key(), name, kind, servings, steps: steps.join('\n'),
      ingredients: ingredients.map(([f, quantity, unit]) => ({ foodId: food(f).id, quantity, unitId: units.get(unit) ?? fail(unit) })),
    });
    for (const [plus, meal, people] of meals) await call('POST', '/household/meals', lan, { requestId: key(), date: day(plus), meal, recipeId, servings: people });
  }

  // ---------- Công thức có sẵn ----------
  for (const who of NEIGHBOURS) {
    const token = await join(who);
    await call('POST', '/household', token, { name: who.home });
    const { library } = await call('GET', '/household/data', token);
    for (const [i, dish] of who.cooks.entries()) {
      await call('POST', '/household/meals', token, { requestId: key(), date: day(i), meal: 'dinner', recipeId: (library.find((r) => r.name === dish) ?? fail(dish)).id, servings: 4 });
    }
  }
  await adminDesk({ call, join, lan, food, units, key });
  const mine = await call('GET', '/household/data', lan);
  const cooked = mine.recipes.find((r) => r.name === 'Canh bí đỏ nấu tôm');
  await call('POST', '/household/cook', minh, { requestId: key(), recipeId: cooked.id, servings: 6, items: [], leftover: { servings: 2, location: 'cool' } });
  for (const dish of FAVOURITES) {
    await call('PUT', `/household/recipes/${([...mine.recipes, ...mine.library].find((r) => r.name === dish) ?? fail(dish)).id}/favourite`, lan, { favourite: true });
  }
}

/** Việc cho quản trị viên: vài mục chờ duyệt, một tài khoản đang khóa, một tài khoản chưa xác minh. */
async function adminDesk({ call, join, lan, food, units, key }) {
  const { items } = await call('GET', '/admin/reviews', lan);
  for (const { type, id, version } of items) await call('PUT', `/admin/reviews/${type}/${id}`, lan, { state: 'ok', version });

  const binh = await join({ name: 'Bình', email: 'binh@example.com' });
  await call('POST', '/household', binh, { name: 'Nhà Bình' });
  const greens = food('Rau muống');
  const { food: added } = await call('POST', '/household/foods', binh, { name: 'Rau den', categoryId: food('Chuối').categoryId, unitId: greens.unitId });
  await call('POST', '/household/recipes', binh, {
    requestId: key(), name: 'Canh rau dền thịt băm', kind: 'soup', servings: 2, steps: '',
    ingredients: [{ foodId: added.id, quantity: 1, unitId: greens.unitId }, { foodId: food('Thịt heo xay').id, quantity: 5000, unitId: units.get('g') }],
  });

  await join({ name: 'Tài khoản thử', email: 'thu@example.com' });
  const { users: [locked] } = await call('GET', '/admin/users?q=thu@example.com', lan);
  await call('PUT', `/admin/users/${locked.id}/locked`, lan, { locked: true });
  const send = mailer.send;
  mailer.send = async () => {};
  try {
    await call('POST', '/admin/users', lan, { name: 'Tuấn', email: 'tuan@example.com' });
  } finally {
    mailer.send = send;
  }
}

/**
 * Mua, dùng, bỏ của mấy tháng trước để trang Thống kê có số liệu. App không cho ghi lùi ngày nên phần này ghi thẳng vào bảng.
 * Mỗi tuần: [món, số lượng, giá, số lần dùng, bỏ đi: 'expired' là quá hạn, 'other' là lý do khác].
 */
const WEEKS = [
  [['Thịt ba chỉ', 500, 85_000, 2], ['Rau muống', 2, 24_000, 1, 'expired'], ['Trứng gà', 10, 38_000, 3], ['Cà chua', 500, 18_000, 2], ['Chuối', 1, 30_000, 1, 'other']],
  [['Thịt gà ta', 1.2, 168_000, 2], ['Bắp cải', 800, 20_000, 1], ['Sữa tươi không đường', 4, 36_000, 3], ['Cam sành', 1, 45_000, 2]],
  [['Tôm sú', 500, 155_000, 1], ['Đậu phụ', 4, 16_000, 1, 'expired'], ['Cải thảo', 700, 21_000, 2], ['Trứng gà', 10, 38_000, 2], ['Cà rốt', 4, 16_000, 2]],
  [['Thịt bò thăn', 400, 128_000, 2], ['Rau mồng tơi', 2, 16_000, 1, 'expired'], ['Khoai tây', 1000, 28_000, 2], ['Táo', 1, 65_000, 2], ['Gạo ST25', 5, 190_000, 4]],
  [['Cá thu', 600, 132_000, 1], ['Dưa chuột', 4, 16_000, 2], ['Cà chua', 700, 24_000, 3], ['Thịt heo xay', 400, 56_000, 2, 'other']],
];

async function pastMonths(household, food) {
  const lists = new Map(); // mỗi tháng một danh sách
  const listOf = async (month) => {
    if (!lists.has(month)) {
      const { id } = await one(
        `INSERT INTO shopping_lists (household_id, name, starts_on, ends_on, status, created_at, closed_at)
         VALUES ($1, $2, $3::date, ($3::date + INTERVAL '1 month - 1 day')::date, 'done', $3::date, $3::date + INTERVAL '1 month') RETURNING id`,
        [household.id, `Đi chợ tháng ${Number(month.slice(5))}`, `${month}-01`]);
      lists.set(month, id);
    }
    return lists.get(month);
  };
  const at = (back, hour) => `${addDays(today(), -back)} ${String(hour).padStart(2, '0')}:00+07`;
  for (let week = 1; week <= 25; week++) {
    const back = 7 * week + 1, listId = await listOf(addDays(today(), -back).slice(0, 7));
    for (const [i, [name, quantity, price, uses, waste]] of WEEKS[(week * 3) % WEEKS.length].entries()) {
      if ((week + i) % 6 === 5) continue; // tuần nào cũng giống hệt nhau thì trông không thật
      const f = food(name), step = quantity < 2 ? 0.1 : 1, part = Math.max(step, Math.floor(quantity / (uses + 1) / step) * step);
      await query('INSERT INTO shopping_items (list_id, food_id, quantity, unit_id, bought_quantity, price, bought_at, bought_key) VALUES ($1, $2, $3, $4, $3, $5, $6, $7)', [
        listId, f.id, quantity, f.unitId, Math.round((price * (100 + ((week * 7) % 9) - 4)) / 100_000) * 1000, at(back, 8), `lich-su-${week}-${i}`]);
      const out = (reason, expired, day) => query('INSERT INTO stock_history (household_id, food_id, quantity, unit_id, reason, expired, happened_at) VALUES ($1, $2, $3, $4, $5, $6, $7)', [household.id, f.id, part, f.unitId, reason, expired, at(day, 18)]);
      for (let use = 0; use < uses; use++) await out('used', false, back - (use % 6));
      if (waste && week % 2 === 0) await out('discarded', waste === 'expired', back - 6);
    }
  }
  for (const [back, name, quantity] of [[1, 'Trứng gà', 3], [1, 'Cà chua', 150], [2, 'Rau muống', 1], [2, 'Thịt ba chỉ', 250], [3, 'Khoai tây', 300]]) {
    const f = food(name);
    await query("INSERT INTO stock_history (household_id, food_id, quantity, unit_id, reason, happened_at) VALUES ($1, $2, $3, $4, 'used', $5)", [household.id, f.id, quantity, f.unitId, at(back, 18)]);
  }
  await query("INSERT INTO leftover_history (household_id, name, servings, reason, expired, happened_at) VALUES ($1, 'Canh cải ngọt', 2, 'discarded', TRUE, $2)", [household.id, at(4, 19)]);
}

const fail = (name) => {
  throw new Error(`Danh mục có sẵn không còn “${name}”, sửa lại scripts/demo_data.js`);
};
