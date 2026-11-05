import { config } from '../config.js';

const SUBJECT = { verify: 'Mã xác minh email', reset: 'Mã đặt lại mật khẩu' };

/**
 * Nơi duy nhất gửi mã ra ngoài. Hiện chưa nối hộp thư: mã in ở cửa sổ máy chủ khi chạy trên máy.
 * Nối hộp thư thật thì chỉ thay hàm send, app không phải đổi gì.
 */
export const mailer = {
  async send({ to, purpose, code }) {
    if (!config.printCodes) {
      console.error('[email] Chưa cấu hình hộp thư nên mã không gửi đi được');
      return;
    }
    console.log(`\n  ${SUBJECT[purpose]} cho ${to}: ${code}  (dùng trong 15 phút)\n`);
  },
};
