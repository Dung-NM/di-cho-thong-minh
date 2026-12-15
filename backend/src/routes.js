import express from 'express';
import { config } from './config.js';
import { fail } from './lib/errors.js';
import * as accounts from './services/accounts.js';
import * as catalog from './services/catalog.js';
import { changed, changedForAll, revOf, waitForChange } from './services/changes.js';
import * as cooking from './services/cooking.js';
import * as devices from './services/devices.js';
import * as eating from './services/eating.js';
import * as fridge from './services/fridge.js';
import { health } from './services/health.js';
import * as households from './services/households.js';
import * as ideas from './services/ideas.js';
import * as leftovers from './services/leftovers.js';
import * as meals from './services/meals.js';
import * as plan from './services/plan.js';
import * as reminders from './services/reminders.js';
import * as reviews from './services/reviews.js';
import * as shopping from './services/shopping.js';
import * as stats from './services/stats.js';
import * as suggest from './services/suggest.js';
import * as users from './services/users.js';

/** App hỏi lại sau mỗi lần hết giờ. Ngắn hơn giới hạn 30 giây của nhiều nơi đặt máy chủ. */
const LONG_POLL = 25_000;

/** Những lời gọi POST chỉ để hỏi, không đổi dữ liệu của nhà. */
const ASKS = ['/reminder', '/ideas', '/menu', '/plan/needs'];

/** Địa chỉ của người dùng, để giới hạn số lần thử. Sau proxy thì req.ip có thể là của Cloudflare, ai cũng như ai; Cloudflare luôn ghi đè tiêu đề này nên không giả được. */
const ipOf = (req) => (config.behindProxy && req.get('cf-connecting-ip')) || req.ip;

const bearer = (req) => /^Bearer (\S+)$/.exec(req.get('authorization') ?? '')?.[1];

async function signedIn(req) {
  req.user = await accounts.userOfToken(bearer(req));
  if (!req.user) fail(401, 'signed_out', 'Bạn đăng nhập lại nhé');
}

/** Mọi đường dẫn về dữ liệu gia đình phải qua đây; services chỉ nhận household này, không nhận id do app gửi lên (NFR-02). */
async function inHousehold(req) {
  req.household = await households.householdOf(req.user.id);
  if (!req.household) fail(403, 'no_household', 'Bạn không còn trong gia đình nào');
}

/** Danh mục chung chỉ quản trị viên được xem đủ và sửa (FR-16). */
async function isAdmin(req) {
  if (req.user.system_role !== 'admin') fail(403, 'not_admin', 'Chỉ quản trị viên làm được việc này');
}

const gate = (check) => async (req, _res, next) => {
  await check(req);
  next();
};

export function routes() {
  const r = express.Router();
  const send = (res, data, status = 200) => res.status(status).json({ data });

  r.post('/auth/register', async (req, res) => send(res, await accounts.register(req.body, ipOf(req)), 201));
  r.post('/auth/verify', async (req, res) => send(res, await accounts.verifyEmail(req.body)));
  r.post('/auth/resend', async (req, res) => send(res, await accounts.resendCode(req.body, ipOf(req))));
  r.post('/auth/login', async (req, res) => send(res, await accounts.login(req.body, ipOf(req))));
  r.post('/auth/reset', async (req, res) => send(res, await accounts.resetPassword(req.body)));

  r.use(gate(signedIn));
  const me = async (req, res, status) => send(res, await households.snapshot(req.user), status);

  r.get('/me', (req, res) => me(req, res));
  r.post('/auth/logout', async (req, res) => {
    await accounts.logout(bearer(req));
    send(res, {});
  });
  r.post('/me/device', async (req, res) => {
    await devices.register(bearer(req), req.body);
    send(res, {});
  });
  r.post('/household', async (req, res) => {
    await households.createHousehold(req.user, req.body);
    await me(req, res, 201);
  });
  r.post('/invites/:id/accept', async (req, res) => {
    await households.acceptInvite(req.user, req.params.id);
    changed((await households.householdOf(req.user.id)).id);
    await me(req, res);
  });
  r.post('/invites/:id/decline', async (req, res) => {
    await households.declineInvite(req.user, req.params.id);
    await me(req, res);
  });

  r.use('/household', gate(inHousehold));
  // Báo trước khi trả lời, để câu trả lời mang đúng số mới và máy vừa gửi khỏi phải lấy lại lần nữa.
  r.use('/household', (req, res, next) => {
    if (req.method === 'GET' || ASKS.includes(req.path)) return next();
    req.touch = () => {
      req.touch = () => {};
      changed(req.household.id);
    };
    const json = res.json.bind(res);
    res.json = (body) => {
      if (res.statusCode < 400) req.touch();
      return json(body);
    };
    next();
  });
  r.post('/household/invites', async (req, res) => {
    await households.invite(req.user, req.household, req.body);
    await me(req, res, 201);
  });
  r.delete('/household/invites/:id', async (req, res) => {
    await households.cancelInvite(req.user, req.household, req.params.id);
    await me(req, res);
  });
  r.delete('/household/members/:id', async (req, res) => {
    await households.removeMember(req.user, req.household, req.params.id);
    await me(req, res);
  });
  r.put('/household/warn-days', async (req, res) => {
    await households.setWarnDays(req.user, req.household, req.body);
    await me(req, res);
  });

  r.post('/household/reminder', async (req, res) => send(res, { reminder: await reminders.take(req.user, req.household) }));

  // Mỗi thay đổi trả về mọi dữ liệu của nhà để app luôn khớp với máy chủ.
  const whole = async (req, res, more, status) => {
    req.touch?.();
    const rev = revOf(req.household.id); // lấy số trước khi đọc: có ai đổi thêm trong lúc đọc thì app sẽ lấy lại
    send(res, { rev, ...(await fridge.everything(req.user, req.household)), ...more }, status);
  };
  r.get('/household/changes', async (req, res) => {
    const gone = new AbortController();
    res.on('close', () => gone.abort());
    send(res, await waitForChange(req.household.id, req.query.since, LONG_POLL, gone.signal));
  });
  r.get('/household/data', (req, res) => whole(req, res));
  r.get('/household/stats', async (req, res) => send(res, await stats.stats(req.household, req.query)));
  r.post('/household/fridge', async (req, res) => {
    await fridge.store(req.user, req.household, req.body);
    await whole(req, res, {}, 201);
  });
  r.put('/household/fridge/:id', async (req, res) => {
    await fridge.update(req.household, req.params.id, req.body);
    await whole(req, res);
  });
  r.post('/household/fridge/:id/out', async (req, res) => {
    const { undoId } = await fridge.takeOut(req.user, req.household, req.params.id, req.body);
    await whole(req, res, { undoId });
  });
  r.post('/household/fridge/undo/:id', async (req, res) => {
    await fridge.undoTakeOut(req.household, req.params.id);
    await whole(req, res);
  });

  r.put('/household/eating', async (req, res) => {
    await eating.saveEating(req.user, req.household, req.body);
    await whole(req, res);
  });
  r.post('/household/ideas', async (req, res) => {
    send(res, await ideas.ideas(req.household, req.body, await fridge.everything(req.user, req.household)));
  });
  r.post('/household/menu', async (req, res) => {
    send(res, await suggest.menu(req.household, req.body, await fridge.everything(req.user, req.household)));
  });
  r.post('/household/menu/save', async (req, res) => {
    const added = await suggest.saveMenu(req.household, req.body);
    await whole(req, res, { added }, 201);
  });
  r.post('/household/cook', async (req, res) => {
    const cookedId = await cooking.cook(req.user, req.household, req.body);
    await whole(req, res, { cookedId }, 201);
  });
  r.post('/household/leftovers/:id/out', async (req, res) => {
    const { undoId } = await leftovers.takeLeftover(req.user, req.household, req.params.id, req.body);
    await whole(req, res, { undoId });
  });

  r.put('/household/lists/:id/assign', async (req, res) => {
    await shopping.assign(req.user, req.household, req.params, req.body);
    await whole(req, res);
  });
  r.post('/household/lists', async (req, res) => {
    const listId = await shopping.create(req.user, req.household, req.body);
    await whole(req, res, { listId }, 201);
  });
  r.post('/household/recipes', async (req, res) => {
    const recipeId = await meals.createRecipe(req.user, req.household, req.body);
    await whole(req, res, { recipeId }, 201);
  });
  r.put('/household/recipes/:id/favourite', async (req, res) => {
    await meals.setFavourite(req.user, req.household, req.params.id, req.body);
    await whole(req, res);
  });
  r.post('/household/meals', async (req, res) => {
    await meals.addMeal(req.household, req.body);
    await whole(req, res, {}, 201);
  });
  // Xem trước không đổi gì, nhưng gửi kèm mọi dữ liệu của nhà để tên món luôn khớp.
  r.post('/household/plan/needs', async (req, res) => {
    const needs = await plan.preview(req.household, req.body);
    await whole(req, res, { needs });
  });
  r.post('/household/plan/list', async (req, res) => {
    const listId = await plan.save(req.user, req.household, req.body);
    await whole(req, res, { listId }, 201);
  });
  for (const [method, path, change] of [
    ['post', 'cook/:id/undo', cooking.undoCook],
    ['put', 'leftovers/:id', leftovers.updateLeftover],
    ['post', 'leftovers/undo/:id', leftovers.undoLeftover],
    ['put', 'lists/:id', shopping.rename],
    ['delete', 'lists/:id', shopping.remove],
    ['post', 'lists/:id/restore', shopping.restore],
    ['put', 'lists/:id/status', shopping.setStatus],
    ['post', 'lists/:id/items', shopping.addItems],
    ['put', 'lists/:id/items/:itemId', shopping.updateItem],
    ['delete', 'lists/:id/items/:itemId', shopping.removeItem],
    ['put', 'recipes/:id', meals.updateRecipe],
    ['delete', 'recipes/:id', meals.removeRecipe],
    ['post', 'recipes/:id/restore', meals.restoreRecipe],
    ['put', 'meals/:id', meals.updateMeal],
    ['delete', 'meals/:id', meals.removeMeal],
  ]) {
    r[method](`/household/${path}`, async (req, res) => {
      await change(req.household, req.params, req.body);
      await whole(req, res);
    });
  }
  r.post('/household/marks', async (req, res) => {
    const results = await shopping.applyMarks(req.user, req.household, req.body);
    await whole(req, res, { results });
  });

  r.get('/household/catalog', async (req, res) => send(res, await catalog.forHousehold(req.household)));
  r.post('/household/foods', async (req, res) => {
    const out = await catalog.addPrivateFood(req.user, req.household, req.body);
    send(res, out, out.existed ? 200 : 201);
  });

  r.use('/admin', gate(isAdmin));
  r.use('/admin', (req, res, next) => {
    if (req.method !== 'GET') res.on('finish', () => res.statusCode < 400 && changedForAll());
    next();
  });
  r.get('/admin/health', async (_req, res) => send(res, await health()));
  r.get('/admin/reviews', async (req, res) => send(res, await reviews.list(req.query)));
  r.put('/admin/reviews/:type/:id', async (req, res) => {
    await reviews.decide(req.params, req.body);
    send(res, {});
  });
  r.get('/admin/users', async (req, res) => send(res, await users.list(req.query)));
  r.post('/admin/users', async (req, res) => send(res, { id: await users.create(req.body) }, 201));
  for (const [method, path, change] of [['put', ':id', users.update], ['put', ':id/locked', users.setLocked], ['delete', ':id', users.remove]]) {
    r[method](`/admin/users/${path}`, async (req, res) => {
      await change(req.user, req.params.id, req.body);
      send(res, {});
    });
  }
  const allCatalog = async (res, status) => send(res, await catalog.forAdmin(), status);
  const allShared = async (res, status) => send(res, { recipes: await meals.shared.all() }, status);
  r.get('/admin/catalog', (_req, res) => allCatalog(res));
  r.get('/admin/recipes', (_req, res) => allShared(res));
  for (const [path, one, all] of [['foods', catalog.foods, allCatalog], ['categories', catalog.categories, allCatalog], ['units', catalog.units, allCatalog], ['recipes', meals.shared, allShared]]) {
    r.post(`/admin/${path}`, async (req, res) => {
      await one.create(req.body, req.user);
      await all(res, 201);
    });
    r.put(`/admin/${path}/:id`, async (req, res) => {
      await one.update(req.params.id, req.body);
      await all(res);
    });
    r.put(`/admin/${path}/:id/hidden`, async (req, res) => {
      await one.setHidden(req.params.id, req.body);
      await all(res);
    });
    r.delete(`/admin/${path}/:id`, async (req, res) => {
      await one.remove(req.params.id);
      await all(res);
    });
  }
  return r;
}
