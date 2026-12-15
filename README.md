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

## Gửi mã xác minh qua email

Chưa nối hộp thư thì mã xác minh email và mã đặt lại mật khẩu in ở cửa sổ máy chủ (đặt `NODE_ENV=production` thì không in nữa).
Muốn gửi thật thì ghi vào `backend/.env` một trong hai cách, rồi chạy lại máy chủ:

- **Gmail**: bật xác minh 2 bước, tạo mật khẩu ứng dụng ở https://myaccount.google.com/apppasswords, rồi ghi
  `SMTP_HOST=smtp.gmail.com`, `SMTP_PORT=465`, `SMTP_USER=địa chỉ Gmail`, `SMTP_PASS=mật khẩu ứng dụng`.
- **Brevo**, khi nơi đặt máy chủ chặn cổng gửi thư: `BREVO_API_KEY=xkeysib-...` và `MAIL_FROM=` địa chỉ đã xác minh ở Brevo.

Lúc bật, máy chủ in ra đang gửi thư bằng cách nào. Thư gửi lỗi thì lý do nằm ở cửa sổ máy chủ.

## Thông báo đẩy

Người được giao món cần mua, hay được mời vào gia đình, nhận thông báo ngay cả khi app đang tắt. Đi qua Firebase Cloud Messaging nên cần tạo dự án một lần:

1. Vào https://console.firebase.google.com, tạo dự án, thêm app Android với tên gói `com.dichothongminh.app`.
2. Tải `google-services.json`, để vào `app/android/app/`, rồi đóng gói lại APK.
3. Project settings, mục Service accounts, bấm Generate new private key. Để tệp này **ngoài** thư mục dự án và ghi đường dẫn vào `FIREBASE_KEY_FILE` trong `backend/.env`.

Hai tệp phải từ cùng một dự án Firebase. Thiếu tệp nào thì app và máy chủ vẫn chạy, chỉ không có thông báo đẩy.
Mã của điện thoại gắn với phiên đăng nhập (`backend/src/services/devices.js`): đăng xuất hay đổi mật khẩu là thôi nhận.

## Đưa máy chủ lên mạng

Render chạy phần Node, Neon giữ dữ liệu PostgreSQL; cả hai có gói miễn phí. Bảng dữ liệu tự tạo ở lần chạy đầu, không phải chép gì từ máy sang.

1. **GitHub**: tạo kho (để riêng tư được) rồi đẩy mã lên. Khóa nằm trong `backend/.env`, tệp này không vào git.
2. **Neon** (https://neon.com): tạo dự án, chọn vùng gần Việt Nam nhất có trong danh sách, chép chuỗi kết nối `postgresql://...`.
3. **Brevo** (https://www.brevo.com): xác minh địa chỉ người gửi, tạo khóa API. Gói miễn phí của Render chặn cổng 465 và 587 nên ở đó không gửi qua Gmail được.
4. **Render** (https://render.com): New, Blueprint, chọn kho. Render đọc `render.yaml` rồi hỏi các giá trị: `DATABASE_URL`, `BREVO_API_KEY`, `MAIL_FROM`,
   `FIREBASE_KEY` (dán cả nội dung tệp khóa service account), `GEMINI_API_KEY`. Hai cái cuối để trống được.
5. Mở `https://<tên>.onrender.com/health`, thấy `"status":"ok"` là cả máy chủ lẫn cơ sở dữ liệu đã chạy. Đóng gói lại APK với `API_URL` là địa chỉ này.

Gói miễn phí ngủ sau 15 phút không ai dùng, lần gọi sau đó chờ khoảng một phút nên app có thể báo máy chủ trả lời quá lâu. Muốn khỏi ngủ thì dùng một dịch vụ gọi
`/alive` mỗi 10 phút. Đừng gọi `/health`: nó hỏi cơ sở dữ liệu, làm Neon thức suốt và hết giờ miễn phí của tháng.

Cấp quyền quản trị từ máy mình: đặt biến `DATABASE_URL` là chuỗi của Neon rồi chạy `npm run admin -- ten@gmail.com` như ở mục Quản trị viên.

## Đóng gói APK

```
cd app
flutter build apk --release --target-platform android-arm64 --dart-define=API_URL=https://dia-chi-may-chu
```

Tệp nằm ở `app/build/app/outputs/flutter-apk/app-release.apk`, chép sang điện thoại rồi cài. `API_URL` được ghi cứng vào APK; không ghi thì app chỉ chạy được trên máy ảo.
Muốn thử trong nhà, điện thoại và máy tính cùng Wi-Fi: đặt `HOST=0.0.0.0` trong `backend/.env`, dùng `API_URL=http://` địa chỉ IP của máy tính `:3000`, và cho Node qua tường lửa Windows.
APK đang ký bằng khóa thử nghiệm của máy này: cài trực tiếp được, chưa đưa lên Google Play được.

## Nhắc hết hạn

Điện thoại tự hẹn khoảng 8 giờ sáng (`app/android/.../Reminders.kt`), tới giờ thì chạy nền `remindMain` trong
`app/lib/main.dart` để hỏi máy chủ; mất mạng thì tính theo dữ liệu giữ trên máy. Câu nhắc viết ở hai nơi,
`backend/src/rules/reminder.js` và `app/lib/data/reminder.dart`, cùng kiểm bằng `backend/test/reminder_cases.json`.
Thêm kênh nhắc mới thì thêm một `ReminderChannel` vào danh sách trong `remindMain`.

## Gợi ý món và thực đơn

Luật xếp hạng món theo tủ và luật xếp thực đơn nằm ở `backend/src/rules/suggest.js`: đủ đồ nấu ngay đứng trước, rồi món dùng
đồ sắp hết hạn, rồi món nhà có sẵn nhiều nguyên liệu. App chỉ hiện kết quả; bữa ăn chỉ được tạo khi người dùng xem lại và bấm lưu.

Dị ứng, chế độ ăn, món không ăn của từng người được dò theo tên thực phẩm, tên món và cách nấu (`backend/src/rules/diets.js`).

**Hôm nay nấu gì** hỏi AI nếu máy chủ có khóa, không thì xếp theo luật. Chọn một cách rồi chạy lại máy chủ:

- Miễn phí, có giới hạn lượt: tạo khóa Gemini ở https://aistudio.google.com/apikey rồi ghi `GEMINI_API_KEY=...` vào `backend/.env`.
  Ở bậc miễn phí, Google dùng nội dung gửi lên để cải thiện sản phẩm, nên chỉ hợp để demo.
- Claude, tính tiền theo lượng dùng:

      ant auth login   # rồi ghi AI=on vào backend/.env; hoặc ghi ANTHROPIC_API_KEY, ant CLI: https://platform.claude.com/docs/en/cli-sdks-libraries/cli/quickstart

Có cả hai thì dùng Gemini. Mẫu mặc định là Gemini 3.5 Flash-Lite (thử ngày 28/12/2026 thì 3.8 Flash bậc miễn phí hay
bận, chờ hơn một phút) hoặc Claude Haiku 5.5, đều ở mức suy nghĩ thấp; đổi bằng `AI_MODEL`. Mỗi nhà hỏi tối đa
20 lần một giờ. Máy chủ gửi đi tên và lượng đồ trong tủ, danh mục, tên công thức, điều cần tránh, ý thích và câu người dùng viết; không gửi tên người,
tên nhà hay email. Khi AI lỗi, hết lượt hoặc từ chối trả lời, app xếp món theo luật và cửa sổ máy chủ ghi lý do.

Câu trả lời của AI không được dùng ngay: `backend/src/rules/ideas.js` loại món dùng thực phẩm không có trong danh mục, sai đơn vị, lượng vô lý, trái điều
phải tránh, hay có cách nấu nhắc tới thứ không nằm trong nguyên liệu. Món chưa có trong app còn qua một lượt hỏi riêng để soát có phải món có thật không
(`realDishes` trong `backend/src/services/ai.js`); không soát được thì không đưa ra. Nên mỗi lần gợi ý tốn 2 đến 4 lần gọi AI. Đánh giá trên 14 tình huống mẫu:

    cd backend && npm run eval   # có khóa AI thì gọi AI khoảng 40 lần, mất vài phút; kết quả ở backend/eval/results.md

Dinh dưỡng mỗi người là số ước tính từ USDA FoodData Central, bộ SR Legacy (4/2018). Mã tra cứu của từng món nằm trong `backend/src/db/migrations/010_nutrition.sql`.

## Cùng nhau đi chợ

Ai trong nhà đổi gì thì các máy khác đang mở app thấy ngay: app giữ một câu hỏi chờ ở `GET /household/changes`, máy chủ trả lời khi có thay đổi. Số đếm nằm trong
bộ nhớ của máy chủ (`backend/src/services/changes.js`) nên chỉ chạy đúng với một tiến trình máy chủ. Muốn chạy nhiều tiến trình thì phải thay bằng LISTEN/NOTIFY của PostgreSQL.

Chủ hộ giao từng món cho người mua ở menu của danh sách, mục Chia việc mua. Người được giao nhận thông báo đẩy.

## Thống kê

Tab Gia đình, dòng Thống kê: năm tuần hoặc năm tháng gần nhất. Tiền lấy từ giá ghi lúc đánh dấu đã mua, món không ghi giá thì đếm riêng chứ không coi là
0 đồng. Món đã dùng, đã bỏ lấy từ lịch sử tủ lạnh; bỏ sau ngày hết hạn thì tính là quá hạn. Tuần bắt đầu từ thứ hai, ngày tính theo giờ Việt Nam.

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

Cũng ở phần Quản trị của tab Gia đình:

- **Duyệt nội dung**: thực phẩm riêng và công thức các nhà tự nhập, có chỉ ra chỗ đáng ngờ (chưa có cách nấu, lượng nhiều bất thường). Quản trị viên không thấy
  nhà nào đã nhập. Công thức bị ẩn thì nhà đó vẫn thấy kèm lý do, sửa rồi lưu là dùng tiếp được.
- **Tài khoản**: tạo, sửa, khóa, xóa. Quản trị viên không đặt mật khẩu hộ; người mới nhận mã qua email rồi tự đặt bằng Quên mật khẩu. Xóa chủ hộ thì người vào nhà
  sớm nhất thành chủ hộ, nhà không còn ai thì bị xóa theo.
- **Hiệu suất máy chủ**: thời gian trả lời theo từng đường dẫn và các lỗi gần đây. Số liệu giữ trong bộ nhớ, bật lại máy chủ thì đếm lại từ đầu, không kèm dữ liệu người dùng.

## Kiểm thử

```
cd backend && npm test                                # đặt TEST_DATABASE_URL thì kiểm trên PostgreSQL thật, trong cơ sở dữ liệu tạo riêng
cd app && flutter analyze && flutter test
cd app/android && ./gradlew :app:testDebugUnitTest     # giờ nhắc; cần JAVA_HOME, dùng được bản kèm Android Studio
```

Ảnh chuẩn của các màn nằm ở `app/test/goldens`, chỉ so được trên Windows; chụp lại bằng
`flutter test --update-goldens test/screenshots_test.dart`.

## Bản quyền của tài nguyên đi kèm

- Phông Plus Jakarta Sans: SIL Open Font License 1.1, `app/assets/fonts/OFL.txt`
- Hình món ăn chuyển từ Fluent Emoji © Microsoft Corporation: MIT, `app/assets/art/LICENSE.txt`
- Biểu tượng Lucide: ISC, `design/icons/LICENSE`
