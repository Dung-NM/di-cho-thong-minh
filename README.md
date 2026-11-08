# Đi chợ thông minh

App Android giúp cả nhà lên thực đơn, đi chợ và dùng hết đồ trong tủ lạnh.

| Thư mục | Nội dung |
|---|---|
| `backend/` | Máy chủ Node + Express, PostgreSQL (chạy trên máy thì dùng bản nhúng PGlite, không phải cài) |
| `app/` | App Flutter, chỉ Android |
| `design/` | Nguồn của bản thiết kế giao diện đã duyệt |

## Chạy trên máy

```
cd backend
npm install
npm start            # http://127.0.0.1:3000

cd app
flutter run          # máy ảo tự gọi tới máy chủ qua 10.0.2.2
```

Chạy trên điện thoại thật cắm cáp: `adb reverse tcp:3000 tcp:3000` rồi `flutter run --dart-define=API_URL=http://127.0.0.1:3000`.

Chưa nối hộp thư: mã xác minh email và mã đặt lại mật khẩu in ở cửa sổ máy chủ. Đặt `NODE_ENV=production` thì
không in mã nữa; trước khi đưa lên mạng phải nối hộp thư ở `backend/src/lib/mailer.js`.

## Quản trị viên

Quản trị viên sửa danh mục chung ở tab Gia đình, mục Danh mục thực phẩm. Cấp quyền theo email đã đăng ký;
nếu dùng cơ sở dữ liệu nhúng thì tắt máy chủ trước:

```
cd backend
npm run admin -- ten@gmail.com         # cấp
npm run admin -- ten@gmail.com --bo    # bỏ
```

Danh mục có sẵn và nguồn của số ngày bảo quản nằm trong `backend/src/db/migrations/003_catalog.sql`.

## Kiểm thử

```
cd backend && npm test
cd app && flutter analyze && flutter test
```

Ảnh chuẩn của các màn nằm ở `app/test/goldens`, chỉ so được trên Windows; chụp lại bằng
`flutter test --update-goldens test/screenshots_test.dart`.

## Bản quyền của tài nguyên đi kèm

- Phông Plus Jakarta Sans: SIL Open Font License 1.1, `app/assets/fonts/OFL.txt`
- Hình món ăn chuyển từ Fluent Emoji © Microsoft Corporation: MIT, `app/assets/art/LICENSE.txt`
- Biểu tượng Lucide: ISC, `design/icons/LICENSE`
