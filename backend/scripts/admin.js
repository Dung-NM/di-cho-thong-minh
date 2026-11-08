// Cấp hoặc bỏ quyền quản trị danh mục:
//   npm run admin -- ten@gmail.com
//   npm run admin -- ten@gmail.com --bo
import { closeDb, one, openDb } from '../src/db/index.js';

const args = process.argv.slice(2);
const revoke = args.includes('--bo');
const email = args.find((a) => !a.startsWith('--'))?.trim();

const run = async () => {
  if (!email) throw new Error('Thiếu email. Ví dụ: npm run admin -- ten@gmail.com');
  await openDb();
  try {
    const user = await one('UPDATE users SET system_role = $2 WHERE lower(email) = lower($1) RETURNING name, email', [email, revoke ? 'user' : 'admin']);
    if (!user) throw new Error(`Chưa có tài khoản nào dùng email ${email}. Đăng ký trong app trước đã.`);
    console.log(revoke ? `${user.name} (${user.email}) không còn là quản trị viên.` : `${user.name} (${user.email}) đã là quản trị viên. Mở lại app để thấy mục Danh mục thực phẩm.`);
  } finally {
    await closeDb();
  }
};

run().catch((e) => {
  console.error(e.message);
  process.exitCode = 1;
});
