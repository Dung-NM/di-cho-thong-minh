@Tags(['screenshot'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'admin_test.dart' show adminDesk, openAdmin;
import 'meal_server.dart';
import 'shop_server.dart';
import 'stats_test.dart' show statsJson;
import 'support.dart';
import 'ui_kit_test.dart' show gallery;

/// Ảnh chuẩn của các màn, đã so với bản thiết kế. Chụp lại: flutter test --update-goldens test/screenshots_test.dart
/// Nét chữ khác nhau đôi chút giữa các hệ điều hành nên ảnh chỉ so được trên Windows.
void main() {
  setUpAll(loadFonts);

  for (final (file, tab) in [('di_cho', 'Đi chợ'), ('tu_lanh', 'Tủ lạnh'), ('bua_an', 'Bữa ăn'), ('gia_dinh', 'Gia đình')]) {
    testWidgets('ảnh $file', (tester) async {
      usePhone(tester);
      await openApp(tester);
      await openTab(tester, tab);
      await settleImages(tester);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$file.png'));
    });
  }

  testWidgets('ảnh mất kết nối', (tester) async {
    usePhone(tester);
    await openApp(tester, server: FakeServer()..offline = true);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/mat_ket_noi.png'));
  });

  Future<void> shot(WidgetTester tester, String file) async {
    await tester.pumpAndSettle();
    await settleImages(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$file.png'));
  }

  testWidgets('ảnh đăng nhập, tạo tài khoản, xác minh', (tester) async {
    usePhone(tester);
    await openApp(tester, signedIn: false, server: FakeServer()..on['POST /auth/register'] = (_) => jsonResponse({'data': {'email': 'minh@example.com', 'resendIn': 60}}, 201));
    await shot(tester, 'dang_nhap');
    await tester.tap(find.text('Đăng ký'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Email'), 'minh@example');
    await tester.enterText(field('Mật khẩu'), '1234');
    await tester.tap(find.text('Đăng ký'));
    FocusManager.instance.primaryFocus?.unfocus();
    await shot(tester, 'tao_tai_khoan_loi');
    await tester.enterText(field('Tên của bạn'), 'Minh');
    await tester.enterText(field('Email'), 'minh@example.com');
    await tester.enterText(field('Mật khẩu'), 'matkhau123');
    await tester.tap(find.text('Đăng ký'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/xac_minh.png'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('ảnh quên và đặt lại mật khẩu', (tester) async {
    usePhone(tester);
    await openApp(tester, signedIn: false, server: FakeServer()..on['POST /auth/resend'] = (_) => jsonResponse({'data': {'resendIn': 0}}));
    await tester.enterText(field('Email'), 'lan@example.com');
    await tester.tap(find.text('Quên mật khẩu?'));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await shot(tester, 'quen_mat_khau');
    await tester.tap(find.text('Gửi mã'));
    await shot(tester, 'dat_mat_khau_moi');
  });

  testWidgets('ảnh vào gia đình', (tester) async {
    usePhone(tester);
    await openApp(tester, server: FakeServer(me: snapshot(invites: [inviteFromMinh])));
    await shot(tester, 'vao_gia_dinh');
  });

  testWidgets('ảnh mời thành viên', (tester) async {
    usePhone(tester);
    await openApp(tester);
    await openTab(tester, 'Gia đình');
    await tester.tap(find.text('Mời thành viên'));
    await shot(tester, 'moi_thanh_vien');
  });

  testWidgets('ảnh danh mục', (tester) async {
    usePhone(tester);
    await openCatalog(tester, adminServer());
    await shot(tester, 'danh_muc');
    await tester.tap(find.text('Loại'));
    await shot(tester, 'danh_muc_loai');
    await tester.tap(find.text('Thịt'));
    await shot(tester, 'sua_loai');
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đơn vị'));
    await shot(tester, 'danh_muc_don_vi');
    await tester.tap(find.text('Thêm đơn vị'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Khối lượng').last);
    await tester.pumpAndSettle();
    await tester.enterText(field('Tên đơn vị'), 'lạng');
    await tester.enterText(field('1 đơn vị bằng bao nhiêu g'), '100');
    FocusManager.instance.primaryFocus?.unfocus();
    await shot(tester, 'don_vi_moi');
  });

  testWidgets('ảnh sửa thực phẩm', (tester) async {
    usePhone(tester);
    await openCatalog(tester, adminServer());
    await tester.scrollUntilVisible(find.text('Hành tây'), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Hành tây'));
    await shot(tester, 'sua_thuc_pham');
    await tester.tap(find.text('Đặt riêng'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await shot(tester, 'sua_thuc_pham_rieng');
  });

  testWidgets('ảnh bộ thành phần', (tester) async {
    usePhone(tester, height: 1240);
    await showWidgetInApp(tester, gallery());
    await settleImages(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/bo_thanh_phan.png'));
  });

  testWidgets('ảnh tủ lạnh có đồ, lọc, sửa món, lấy ra', (tester) async {
    usePhone(tester);
    await openFridge(tester, fridgeServer());
    await shot(tester, 'tu_co_do');
    await tester.tap(find.byTooltip('Lọc'));
    await shot(tester, 'loc_tu');
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thịt bò thăn'));
    await shot(tester, 'sua_mon');
    await tester.tap(find.text('T3 29/12'));
    await shot(tester, 'chon_han');
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lấy ra khỏi tủ'));
    await shot(tester, 'lay_ra');
    await tester.tap(find.text('Đã dùng'));
    await shot(tester, 'hoan_tac');
  });

  testWidgets('ảnh cất đồ vào tủ, thêm món mới', (tester) async {
    usePhone(tester);
    await openFridge(tester, fridgeServer(fridge: fridgeJson()));
    await tester.tap(find.text('Cất đồ vào tủ'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Thêm Thịt bò thăn'));
    await shot(tester, 'cat_vao_tu');
    await tester.enterText(find.byType(TextField).hitTestable(), 'rau dền');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thêm “Rau dền”'));
    await shot(tester, 'them_mon_moi');
  });

  testWidgets('ảnh nhắc hết hạn: mời bật thông báo, máy đang tắt, mở từ thông báo', (tester) async {
    usePhone(tester);
    final reminders = FakeReminders(allowed: false, canAsk: true);
    await openApp(tester, server: fridgeServer(), reminders: reminders);
    await shot(tester, 'moi_bat_thong_bao');
    await tester.tap(find.text('Không cần'));
    await tester.pumpAndSettle();
    await openTab(tester, 'Gia đình');
    await shot(tester, 'dang_tat_thong_bao');
    reminders.tapNotification();
    await shot(tester, 'sap_het_han');
  });

  testWidgets('ảnh ngưỡng nhắc hạn', (tester) async {
    usePhone(tester);
    await openApp(tester);
    await openTab(tester, 'Gia đình');
    await tapVisible(tester, find.text('Nhắc hết hạn'));
    await shot(tester, 'nhac_het_han');
  });

  /// Dữ liệu giống bản thiết kế để so từng màn.
  ShopServer market() => ShopServer(
    lists: [
      weekendList(),
      listJson(2, 'Đồ ăn sáng', 'draft', [shopItem(21, 7, 10, 5), shopItem(22, 8, 4, 8), shopItem(23, 1, 500, 1), shopItem(24, 10, 1, 2)], startsOn: '2026-12-29'),
      listJson(3, 'Đi chợ tuần trước', 'done', [shopItem(31, 10, 500, 1), shopItem(32, 8, 4, 8, bought: boughtJson(4, price: 128000))], startsOn: '2026-12-20', endsOn: '2026-12-26'),
      listJson(4, 'Mua đồ nướng', 'cancelled', [shopItem(41, 1, 500, 1)], startsOn: '2026-12-18'),
    ],
    items: fullFridge(),
    usual: [{'foodId': 10, 'quantity': 500, 'unitId': 1, 'location': 'cool'}],
  );

  testWidgets('ảnh đi chợ: các danh sách, tạo mới, chọn món', (tester) async {
    usePhone(tester);
    await openApp(tester, server: market());
    await shot(tester, 'cac_danh_sach');
    await tester.tap(find.text('Tạo danh sách'));
    await shot(tester, 'danh_sach_moi');
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đồ ăn sáng'));
    await shot(tester, 'danh_sach_nhap');
    await tester.tap(find.text('Trứng gà'));
    await shot(tester, 'sua_dong');
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tùy chọn danh sách'));
    await shot(tester, 'tuy_chon_danh_sach');
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thêm món'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Thêm Trứng gà'));
    await shot(tester, 'them_vao_danh_sach');
  });

  testWidgets('ảnh đi chợ: đang mua, ghi khi mua, mất mạng, đã hoàn thành', (tester) async {
    usePhone(tester);
    final server = market();
    await openApp(tester, server: server);
    await tester.tap(find.text('Đi chợ cuối tuần'));
    await shot(tester, 'dang_mua');
    await tester.tap(find.text('Thịt bò thăn'));
    await shot(tester, 'ghi_khi_mua');
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    server.offline = true;
    await tester.tap(find.byTooltip('Đánh dấu đã mua Cà chua'));
    await tester.pump(const Duration(milliseconds: 500));
    await shot(tester, 'mat_mang');
    server.offline = false;
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đi chợ tuần trước'));
    await shot(tester, 'da_hoan_thanh');
  });

  testWidgets('ảnh bữa ăn: kế hoạch, thêm món, dời bữa', (tester) async {
    usePhone(tester);
    await openApp(tester, server: MealServer());
    await openTab(tester, 'Bữa ăn');
    await shot(tester, 'ke_hoach');
    await tester.tap(find.byTooltip('Thêm món ngày 29/12'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ba chỉ rang'));
    await shot(tester, 'them_vao_ke_hoach');
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thịt bò xào hành tây'));
    await shot(tester, 'doi_bua');
  });

  testWidgets('ảnh bữa ăn: công thức, xem, sửa', (tester) async {
    usePhone(tester);
    await openApp(tester, server: MealServer(library: someLibrary())..favourites.add(502));
    await openTab(tester, 'Bữa ăn');
    await tester.tap(find.text('Công thức'));
    await shot(tester, 'cac_cong_thuc');
    await tester.tap(find.text('Thịt bò xào hành tây'));
    await shot(tester, 'xem_cong_thuc');
    await tester.tap(find.byTooltip('Tùy chọn công thức'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sửa công thức'));
    await shot(tester, 'sua_cong_thuc');
    await tester.tap(find.text('Hành tây'));
    await shot(tester, 'sua_nguyen_lieu');
  });

  testWidgets('ảnh chia việc mua', (tester) async {
    usePhone(tester);
    final list = weekendList();
    final items = (list['items'] as List).cast<Map<String, dynamic>>();
    items[0]['assignedTo'] = 1;
    items[2]['assignedTo'] = 2;
    items[4]['bought'] = boughtJson(12, price: 42000, by: 3);
    await openApp(tester, server: ShopServer(lists: [list]));
    await tester.tap(find.text('Đi chợ cuối tuần'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Đã mua 1 món'));
    await shot(tester, 'phan_cua_ai');
    await tester.tap(find.byTooltip('Tùy chọn danh sách'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chia việc mua'));
    await shot(tester, 'chia_viec');
  });

  testWidgets('ảnh quản trị', (tester) async {
    usePhone(tester);
    final server = adminDesk();
    await openAdmin(tester, server, 'Tài khoản');
    await shot(tester, 'tai_khoan');
    await tapVisible(tester, find.text('Bình'));
    await shot(tester, 'sua_tai_khoan');
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('Quay lại'));
      await tester.pumpAndSettle();
    }
    await tapVisible(tester, find.text('Duyệt nội dung'));
    await shot(tester, 'duyet_noi_dung');
    await tapVisible(tester, find.text('Bò kho gừng'));
    await shot(tester, 'duyet_cong_thuc');
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('Quay lại'));
      await tester.pumpAndSettle();
    }
    await shot(tester, 'gia_dinh_quan_tri');
    await tapVisible(tester, find.text('Hiệu suất máy chủ'));
    await shot(tester, 'hieu_suat');
  });

  testWidgets('ảnh thống kê', (tester) async {
    usePhone(tester, height: 1900);
    await openApp(tester, server: FakeServer()..on['GET /household/stats'] = (_) => jsonResponse({'data': statsJson()}));
    await openTab(tester, 'Gia đình');
    await tester.tap(find.text('Thống kê'));
    await shot(tester, 'thong_ke');
    await tester.tap(find.bySemanticsLabel(RegExp('^Tháng 11, chi')));
    await shot(tester, 'thong_ke_thang_truoc');
  });

  testWidgets('ảnh ăn uống và hỏi AI', (tester) async {
    usePhone(tester);
    final server = MealServer(items: fullFridge(), library: someLibrary())
      ..eating = (eaters: [eaterJson(1, 'Lan', allergies: ['egg'], avoid: [9], taste: 'Ăn nhạt, thích món kho'), eaterJson(2, 'Minh', diet: 'no_beef'), eaterJson(3, 'Hoa')], conflicts: [conflictJson(503, 1, 'allergy', 'egg'), conflictJson(2, 2, 'diet', 'no_beef'), conflictJson(2, 1, 'avoid', 9)], ai: true)
      ..ideas = {'by': 'ai', 'reason': null, 'ideas': [newDishJson(), ideaJson(4, 'Thịt ba chỉ rang nhanh, hợp bữa tối bận rộn.'), ideaJson(1)]};
    await openApp(tester, server: server);
    await openTab(tester, 'Gia đình');
    await shot(tester, 'gia_dinh_an_uong');
    await tester.tap(find.text('Ăn uống của tôi'));
    await shot(tester, 'an_uong');
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();
    await openTab(tester, 'Bữa ăn');
    await tester.tap(find.text('Hôm nay nấu gì'));
    await shot(tester, 'nau_gi');
    await tester.tap(find.text('Gợi ý món'));
    await shot(tester, 'goi_y_mon');
    await tester.tap(find.text('Bò hầm cà chua'));
    await shot(tester, 'mon_moi');
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Công thức'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thịt bò xào hành tây'));
    await shot(tester, 'mon_phai_tranh');
  });

  testWidgets('ảnh gợi ý món và thực đơn', (tester) async {
    usePhone(tester);
    final server = MealServer(items: fullFridge(), library: someLibrary(), suggestions: [suggestJson(503, spices: [9], expiring: [7]), suggestJson(2, missing: [1], expiring: [1]), suggestJson(1, missing: [6, 10])])
      ..menu = [dishJson('2026-12-27', 'dinner', 2, [1]), dishJson('2026-12-27', 'dinner', 503, [501]), dishJson('2026-12-28', 'dinner', 502, [1]), dishJson('2026-12-28', 'dinner', 3)];
    await openApp(tester, server: server);
    await openTab(tester, 'Bữa ăn');
    await tester.tap(find.text('Gợi ý thực đơn'));
    await shot(tester, 'goi_y_thuc_don');
    await tester.tap(find.text('Xem gợi ý'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gà kho gừng'));
    await shot(tester, 'thuc_don');
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Công thức'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hợp với tủ'));
    await shot(tester, 'hop_voi_tu');
    await tester.tap(find.text('Thịt bò xào hành tây'));
    await shot(tester, 'nha_con_thieu');
  });

  testWidgets('ảnh nấu xong, món đã nấu, kiểm tra tủ', (tester) async {
    usePhone(tester);
    await openApp(tester, server: MealServer(items: fullFridge(), leftovers: [leftoverJson(1, 'Canh chua cá lóc', 2), leftoverJson(2, 'Sườn rim', 3, location: 'freezer', left: 40)]));
    await openTab(tester, 'Tủ lạnh');
    await shot(tester, 'tu_mon_da_nau');
    await tester.tap(find.text('Canh chua cá lóc'));
    await shot(tester, 'mon_da_nau');
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kiểm tra tủ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đã hết').first);
    await shot(tester, 'kiem_tra_tu');
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();
    await openTab(tester, 'Bữa ăn');
    await tester.tap(find.text('Thịt bò xào hành tây'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đã nấu món này'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Thêm một phần'));
    await shot(tester, 'nau_xong');
  });

  testWidgets('ảnh danh sách từ kế hoạch: chọn ngày, xem trước', (tester) async {
    usePhone(tester);
    await openApp(tester, server: MealServer()..needs = weekNeeds());
    await openTab(tester, 'Bữa ăn');
    await tester.tap(find.text('Tạo danh sách mua'));
    await shot(tester, 'chon_ngay_mua');
    await tester.tap(find.text('Xem trước'));
    await shot(tester, 'can_mua');
  });

  testWidgets('ảnh danh sách từ kế hoạch: tủ đã đủ', (tester) async {
    usePhone(tester);
    await openApp(tester, server: MealServer()..needs = needsJson([needJson(9, 6, need: 3, have: 3, buy: 0, stock: 6), needJson(8, 8, need: 1, have: 1, buy: 0)]));
    await openTab(tester, 'Bữa ăn');
    await tester.tap(find.text('Tạo danh sách mua'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xem trước'));
    await shot(tester, 'tu_da_du');
  });
}
