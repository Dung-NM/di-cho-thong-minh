// Đánh giá gợi ý món: npm run eval. Chạy trên cơ sở dữ liệu trong bộ nhớ, không đụng dữ liệu thật.
// Luôn chấm cách xếp theo luật; có khóa AI thì chấm thêm AI (khoảng 40 lần gọi, tính vào lượt miễn phí hoặc tiền của tài khoản). Bảng và danh sách món để đọc lại nằm ở eval/results.md.
import { writeFile } from 'node:fs/promises';
import { setTimeout as sleep } from 'node:timers/promises';
import { config } from '../src/config.js';
import { closeDb, openDb } from '../src/db/index.js';
import { addDays, today } from '../src/rules/expiry.js';
import { cover, lotsOf } from '../src/rules/suggest.js';
import { ready } from '../src/services/ai.js';
import { forHousehold } from '../src/services/catalog.js';
import { kitchenFor, think } from '../src/services/ideas.js';
import { library } from '../src/services/meals.js';
import { CASES } from './cases.js';

const WARN_DAYS = 3;
/** Phải mua thêm nhiều hơn chừng này món thì coi như không nấu được hôm nay. */
const MOST_MISSING = 2;

await openDb({ databaseUrl: '', dataDir: 'memory://' });
const nobody = { id: null }, view = { catalog: await forHousehold(nobody), recipes: [], library: await library(nobody) };
await closeDb();
const foods = new Map(view.catalog.foods.map((f) => [f.name, f]));

async function grade(c, useAi) {
  const stock = c.stock.map(([name, quantity, left]) => ({ foodId: foods.get(name).id, quantity, unitId: foods.get(name).unitId, expiresOn: left === undefined ? null : addDays(today(), left) }));
  const eaters = c.eaters.map((e, i) => ({ userId: i + 1, ...e }));
  const { kitchen, recipes } = kitchenFor(view, eaters), started = performance.now();
  const out = await think({ kitchen, recipes, stock, eaters, servings: c.servings, wish: c.wish ?? '', on: today(), warnDays: WARN_DAYS, useAi });
  const seconds = (performance.now() - started) / 1000;
  const picked = useAi ? out.ideas.filter((i) => i.why) : out.ideas;
  const lots = lotsOf(stock, kitchen), soon = new Set(stock.filter((s) => s.expiresOn && s.expiresOn >= today() && s.expiresOn <= addDays(today(), WARN_DAYS)).map((s) => s.foodId));
  const dishes = picked.map((i) => {
    const recipe = i.dish ?? recipes.find((r) => r.id === i.recipeId), names = recipe.ingredients.map((x) => kitchen.foods.get(x.foodId).name);
    const main = cover(recipe, c.servings, lots, kitchen, today()).filter((x) => !x.spice), missing = main.filter((x) => x.share < 0.999).map((x) => kitchen.foods.get(x.foodId).name);
    const text = `${recipe.name} ${names.join(' ')} ${recipe.steps} `.toLowerCase();
    return {
      name: recipe.name, isNew: Boolean(i.dish), why: i.why, missing, steps: i.dish?.steps,
      wanted: !c.must || c.must.some((w) => ` ${text.replace(/[^\p{L}]+/gu, ' ')} `.includes(` ${w} `)), feasible: missing.length <= MOST_MISSING, allowed: !c.never.some((w) => text.includes(w)) && !(c.gone ?? []).some((n) => names.includes(n) && !missing.includes(n)), saves: main.some((x) => soon.has(x.foodId) && x.share > 0),
    };
  });
  return { dishes, soon: soon.size > 0, rejected: out.rejected, asked: out.raw?.length ?? 0, failed: useAi && !out.raw, seconds };
}

const percent = (n, of) => (of ? `${Math.round((n / of) * 100)}%` : '–');
const count = (list, key) => list.filter((d) => d[key]).length;
const table = [], detail = [];
for (const useAi of ready() ? [false, true] : [false]) {
  const who = useAi ? `AI (${config.ai.model})` : 'Theo luật';
  // Hỏi ít một để không chạm giới hạn số lần gọi; bậc miễn phí của Gemini cho 15 lần mỗi phút nên hỏi từng tình huống, cách nhau 12 giây.
  const slow = useAi && config.ai.provider === 'gemini', results = [], group = slow ? 1 : 3;
  for (let i = 0; i < CASES.length; i += group) {
    if (slow && i) await sleep(12_000);
    results.push(...(await Promise.all(CASES.slice(i, i + group).map((c) => grade(c, useAi)))));
  }
  const all = results.flatMap((r) => r.dishes), withSoon = results.filter((r) => r.soon).flatMap((r) => r.dishes);
  const rejected = results.flatMap((r) => r.rejected), asked = results.reduce((n, r) => n + r.asked, 0);
  table.push(`| ${who} | ${all.length} | ${percent(count(all, 'feasible'), all.length)} | ${percent(count(all, 'allowed'), all.length)} | ${percent(count(withSoon, 'saves'), withSoon.length)} | ${useAi ? `${rejected.length}/${asked}` : '–'} | ${useAi ? `${(results.reduce((n, r) => n + r.seconds, 0) / results.length).toFixed(1)} giây` : '–'} | ${useAi ? `${results.filter((r) => count(r.dishes, 'isNew') >= 2).length}/${results.length}` : '–'} | ${percent(count(results.filter((_, i) => CASES[i].must).flatMap((r) => r.dishes), 'wanted'), results.filter((_, i) => CASES[i].must).flatMap((r) => r.dishes).length)} |`);
  detail.push(`## ${who}`, '', ...CASES.flatMap((c, i) => [
    `### ${c.name}`, '', ...(results[i].failed ? ['AI không trả lời được.'] : []),
    ...results[i].dishes.map((d) => `- **${d.name}**${d.isNew ? ' (món mới)' : ''}${d.wanted ? '' : ' ✗ không đúng ý'}${d.feasible ? '' : ' ✗ thiếu nhiều đồ'}${d.allowed ? '' : ' ✗ CÓ THỨ PHẢI TRÁNH'}${d.saves ? ' ✓ dùng đồ sắp hết hạn' : ''}${d.missing.length ? `. Mua thêm: ${d.missing.join(', ')}` : ''}${d.why ? `. ${d.why}` : ''}`),
    ...results[i].rejected.map((r) => `- ~~${r.name}~~: bị loại vì ${r.reason}`), '',
  ]));
}

const report = [
  '# Đánh giá gợi ý món', '',
  `${CASES.length} tình huống trong \`cases.js\`. Khả thi: phải mua thêm nhiều nhất ${MOST_MISSING} món, không kể gia vị. Đúng ràng buộc: không có chữ nào trong danh sách cấm ghi tay của tình huống, và không coi đồ quá hạn là còn dùng được. Giảm lãng phí: dùng ít nhất một món còn tối đa ${WARN_DAYS} ngày.`, '',
  '| Cách gợi ý | Số món | Khả thi | Đúng ràng buộc | Giảm lãng phí | Bị bước kiểm tra loại | Chờ trung bình | Tình huống có đủ 2 món mới | Đúng ý (tình huống có chữ bắt buộc) |', '| --- | --- | --- | --- | --- | --- | --- | --- | --- |', ...table, '',
  ...(ready() ? [] : ['Chưa có khóa AI nên mới chấm cách xếp theo luật.', '']), ...detail,
].join('\n');
await writeFile(new URL('results.md', import.meta.url), report);
console.log(report.split('\n## ')[0]);
