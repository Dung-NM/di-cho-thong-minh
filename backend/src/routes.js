import express from 'express';
import { fail } from './lib/errors.js';
import * as accounts from './services/accounts.js';
import * as households from './services/households.js';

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

const gate = (check) => async (req, _res, next) => {
  await check(req);
  next();
};

export function routes() {
  const r = express.Router();
  const send = (res, data, status = 200) => res.status(status).json({ data });

  r.post('/auth/register', async (req, res) => send(res, await accounts.register(req.body, req.ip), 201));
  r.post('/auth/verify', async (req, res) => send(res, await accounts.verifyEmail(req.body)));
  r.post('/auth/resend', async (req, res) => send(res, await accounts.resendCode(req.body, req.ip)));
  r.post('/auth/login', async (req, res) => send(res, await accounts.login(req.body, req.ip)));
  r.post('/auth/reset', async (req, res) => send(res, await accounts.resetPassword(req.body)));

  r.use(gate(signedIn));
  const me = async (req, res, status) => send(res, await households.snapshot(req.user), status);

  r.get('/me', (req, res) => me(req, res));
  r.post('/auth/logout', async (req, res) => {
    await accounts.logout(bearer(req));
    send(res, {});
  });
  r.post('/household', async (req, res) => {
    await households.createHousehold(req.user, req.body);
    await me(req, res, 201);
  });
  r.post('/invites/:id/accept', async (req, res) => {
    await households.acceptInvite(req.user, req.params.id);
    await me(req, res);
  });
  r.post('/invites/:id/decline', async (req, res) => {
    await households.declineInvite(req.user, req.params.id);
    await me(req, res);
  });

  r.use('/household', gate(inHousehold));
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
  return r;
}
