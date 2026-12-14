import { test } from 'node:test';
import assert from 'node:assert/strict';
import net from 'node:net';
import { config } from '../src/config.js';
import { mailer } from '../src/lib/mailer.js';

const use = (t, mail, printCodes = true) => {
  const before = { mail: config.mail, printCodes: config.printCodes };
  Object.assign(config, { mail: { from: '', brevoKey: '', smtp: null, ...mail }, printCodes });
  t.after(() => Object.assign(config, before));
};
const mail = { to: 'lan@example.com', purpose: 'verify', code: '123456' };

test('Brevo: gửi đúng người, đúng mã; bị từ chối thì báo lỗi', async (t) => {
  use(t, { brevoKey: 'khoa', from: 'Nhà mình <nha@example.com>' });
  let status = 201;
  const fetched = t.mock.method(globalThis, 'fetch', async () => new Response('{"message":"sai khóa"}', { status }));
  await mailer.send(mail);
  const [url, { headers, body }] = fetched.mock.calls[0].arguments, sent = JSON.parse(body);
  assert.equal(url, 'https://api.brevo.com/v3/smtp/email');
  assert.equal(headers['api-key'], 'khoa');
  assert.deepEqual([sent.sender, sent.to, sent.subject], [{ name: 'Nhà mình', email: 'nha@example.com' }, [{ email: mail.to }], '123456 là mã xác minh email']);
  assert.match(sent.textContent, /của bạn: 123456\n/);
  status = 401;
  await assert.rejects(mailer.send(mail), /Brevo trả lời 401/);
});

test('SMTP: thư tới được máy chủ thư', async (t) => {
  let data = '', reading = false;
  const rcpt = [];
  const server = net.createServer((c) => {
    c.write('220 thu\r\n');
    c.on('error', () => {});
    c.on('data', (chunk) => {
      for (const line of String(chunk).split('\r\n').slice(0, -1)) {
        if (reading) {
          if (line !== '.') { data += `${line}\n`; continue; }
          reading = false;
        } else if (line === 'DATA') {
          reading = true;
          c.write('354 gui di\r\n');
          continue;
        } else if (line.startsWith('RCPT')) rcpt.push(line);
        c.write(line === 'QUIT' ? '221 tam biet\r\n' : '250 duoc\r\n');
      }
    });
  }).listen(0, '127.0.0.1');
  await new Promise((r) => server.once('listening', r));
  t.after(() => server.close());
  use(t, { from: 'nha@example.com', smtp: { host: '127.0.0.1', port: server.address().port, secure: false } });
  await mailer.send({ ...mail, purpose: 'reset' });
  assert.deepEqual(rcpt, ['RCPT TO:<lan@example.com>']);
  assert.match(data, /123456/);
  assert.match(data, /nha@example\.com/);
});

test('chưa nối hộp thư: máy mình thì in mã, máy chủ thật thì không', async (t) => {
  const log = t.mock.method(console, 'log', () => {}), error = t.mock.method(console, 'error', () => {});
  use(t, {});
  await mailer.send(mail);
  assert.match(log.mock.calls[0].arguments[0], /123456/);
  config.printCodes = false;
  await mailer.send(mail);
  assert.equal(log.mock.callCount(), 1);
  assert.doesNotMatch(error.mock.calls[0].arguments[0], /123456/);
});
