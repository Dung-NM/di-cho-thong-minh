import nodemailer from 'nodemailer';
import { config } from '../config.js';

const SUBJECT = { verify: 'Mã xác minh email', reset: 'Mã đặt lại mật khẩu' };
const TIMEOUT = 15_000;

/** "Tên <địa chỉ>" hoặc chỉ địa chỉ. */
function readSender(from) {
  const m = /^\s*"?([^"<]*?)"?\s*<([^>]+)>\s*$/.exec(from);
  return { name: m?.[1] || 'Đi chợ thông minh', email: (m?.[2] ?? from).trim() };
}

/** Qua cổng 443, dùng khi nơi đặt máy chủ chặn cổng gửi thư. */
async function sendByBrevo({ from, brevoKey }, to, subject, text) {
  const res = await fetch('https://api.brevo.com/v3/smtp/email', {
    method: 'POST',
    headers: { 'api-key': brevoKey, 'content-type': 'application/json', accept: 'application/json' },
    body: JSON.stringify({ sender: readSender(from), to: [{ email: to }], subject, textContent: text }),
    signal: AbortSignal.timeout(TIMEOUT),
  });
  if (!res.ok) throw new Error(`Brevo trả lời ${res.status}: ${(await res.text()).slice(0, 200)}`);
}

async function sendBySmtp({ from, smtp }, to, subject, text) {
  const { name, email } = readSender(from);
  const transport = nodemailer.createTransport({ ...smtp, connectionTimeout: TIMEOUT, greetingTimeout: TIMEOUT, socketTimeout: TIMEOUT });
  await transport.sendMail({ from: { name, address: email }, to, subject, text });
}

/** Nơi duy nhất gửi mã ra ngoài: qua Brevo, qua SMTP, hoặc in ở cửa sổ máy chủ khi chưa nối hộp thư. */
export const mailer = {
  async send({ to, purpose, code }) {
    const { mail } = config, subject = SUBJECT[purpose];
    const text = `${subject} của bạn: ${code}\n\nMã dùng được trong 15 phút. Đừng đưa mã này cho ai. Nếu bạn không yêu cầu mã, cứ bỏ qua thư này.\n\nĐi chợ thông minh`;
    if (mail.brevoKey) return sendByBrevo(mail, to, `${code} là ${subject.toLowerCase()}`, text);
    if (mail.smtp) return sendBySmtp(mail, to, `${code} là ${subject.toLowerCase()}`, text);
    if (!config.printCodes) {
      console.error('[email] Chưa cấu hình hộp thư nên mã không gửi đi được');
      return;
    }
    console.log(`\n  ${subject} cho ${to}: ${code}  (dùng trong 15 phút)\n`);
  },
};
