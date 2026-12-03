# Đi chợ thông minh

App Android giúp cả nhà lên thực đơn, đi chợ và dùng hết đồ trong tủ lạnh.

| Thư mục | Nội dung |
|---|---|
| `backend/` | Máy chủ Node + Express, PostgreSQL (chạy trên máy thì dùng bản nhúng PGlite, không phải cài) |
| `app/` | App Flutter: Android, và bản web để demo |
| `design/` | Nguồn của bản thiết kế giao diện đã duyệt |

## Demo trên laptop

Bấm đúp `Chay demo.bat`. Trình duyệt tự mở http://127.0.0.1:3000 với một gia đình mẫu; đóng cửa sổ lệnh là tắt.
Đăng nhập bằng `lan@example.com` (chủ hộ, quản trị danh mục) hoặc `minh@example.com` (thành viên), mật khẩu `matkhau123`.
Muốn demo hai người cùng lúc thì mở thêm một cửa sổ ẩn danh.

- `Lam moi du lieu mau.bat` xóa dữ liệu demo rồi tạo lại theo ngày hôm nay. Dữ liệu demo nằm riêng ở `backend/data/demo`.
- Sửa mã trong `app/` thì lần chạy sau tự đóng gói lại bản web (khoảng một phút). Cần có Node và Flutter trên máy.
- Bản web là cùng một app Flutter với bản Android, trên màn hình rộng thì nằm trong khung cỡ điện thoại
  (`app/lib/ui/phone_frame.dart`). Khác bản Android: không báo hết hạn khi đã đóng trang, và cần máy chủ đang chạy mới mở được.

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

## Nhắc hết hạn

Điện thoại tự hẹn khoảng 8 giờ sáng (`app/android/.../Reminders.kt`), tới giờ thì chạy nền `remindMain` trong
`app/lib/main.dart` để hỏi máy chủ; mất mạng thì tính theo dữ liệu giữ trên máy. Câu nhắc viết ở hai nơi,
`backend/src/rules/reminder.js` và `app/lib/data/reminder.dart`, cùng kiểm bằng `backend/test/reminder_cases.json`.
Thêm kênh nhắc mới thì thêm một `ReminderChannel` vào danh sách trong `remindMain`.

## Gợi ý món và thực đơn

Luật xếp hạng món theo tủ và luật xếp thực đơn nằm ở `backend/src/rules/suggest.js`: đủ đồ nấu ngay đứng trước, rồi món dùng
đồ sắp hết hạn, rồi món nhà có sẵn nhiều nguyên liệu. App chỉ hiện kết quả; bữa ăn chỉ được tạo khi người dùng xem lại và bấm lưu.

## Quản trị viên

Quản trị viên sửa danh mục chung ở tab Gia đình, mục Danh mục thực phẩm. Cấp quyền theo email đã đăng ký;
nếu dùng cơ sở dữ liệu nhúng thì tắt máy chủ trước:

```
cd backend
npm run admin -- ten@gmail.com         # cấp
npm run admin -- ten@gmail.com --bo    # bỏ
```

Danh mục có sẵn và nguồn của số ngày bảo quản nằm trong `backend/src/db/migrations/003_catalog.sql`.
30 công thức có sẵn nằm trong `007_recipe_library.sql`; quản trị viên sửa tiếp ở mục Công thức có sẵn.

## Kiểm thử

```
cd backend && npm test
cd app && flutter analyze && flutter test
cd app/android && ./gradlew :app:testDebugUnitTest     # giờ nhắc; cần JAVA_HOME, dùng được bản kèm Android Studio
```

Ảnh chuẩn của các màn nằm ở `app/test/goldens`, chỉ so được trên Windows; chụp lại bằng
`flutter test --update-goldens test/screenshots_test.dart`.

## Bản quyền của tài nguyên đi kèm

- Phông Plus Jakarta Sans: SIL Open Font License 1.1, `app/assets/fonts/OFL.txt`
- Hình món ăn chuyển từ Fluent Emoji © Microsoft Corporation: MIT, `app/assets/art/LICENSE.txt`
- Biểu tượng Lucide: ISC, `design/icons/LICENSE`
