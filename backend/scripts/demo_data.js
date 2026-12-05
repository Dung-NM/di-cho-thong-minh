// Dữ liệu mẫu để demo: một gia đình hai người, ngày tháng tính theo hôm nay.
// Đi qua đúng các đường dẫn app dùng, nên dữ liệu mẫu luôn hợp lệ như người dùng tự nhập.
import { query } from '../src/db/index.js';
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
  ['Trứng gà', 10], ['Cà rốt', 3], ['Hành lá', 50], ['Hành tây', 4], ['Tỏi', 3], ['Khoai tây', 600], ['Tôm sú', 300],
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
  await buyList(minh, 'Đi chợ hôm nay', 0, 0, SHOPPING);
  const { listId: draft } = await call('POST', '/household/lists', lan, { requestId: key(), name: 'Đồ khô tháng sau', startsOn: day(7), endsOn: day(13) });
  await call('POST', `/household/lists/${draft}/items`, lan, { requestId: key(), items: [['Gạo ST25', 10], ['Mì trứng', 5], ['Dầu ăn', 2]].map(line) });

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
  const mine = await call('GET', '/household/data', lan);
  const cooked = mine.recipes.find((r) => r.name === 'Canh bí đỏ nấu tôm');
  await call('POST', '/household/cook', minh, { requestId: key(), recipeId: cooked.id, servings: 6, items: [], leftover: { servings: 2, location: 'cool' } });
  for (const dish of FAVOURITES) {
    await call('PUT', `/household/recipes/${([...mine.recipes, ...mine.library].find((r) => r.name === dish) ?? fail(dish)).id}/favourite`, lan, { favourite: true });
  }
}

const fail = (name) => {
  throw new Error(`Danh mục có sẵn không còn “${name}”, sửa lại scripts/demo_data.js`);
};
