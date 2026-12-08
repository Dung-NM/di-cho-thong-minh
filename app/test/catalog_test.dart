import 'package:di_cho_thong_minh/data/catalog.dart';
import 'package:di_cho_thong_minh/data/text.dart';
import 'package:di_cho_thong_minh/features/catalog/ladder.dart';
import 'package:di_cho_thong_minh/ui/inputs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

Future<void> _openFood(WidgetTester tester, String name) async {
  await tester.enterText(find.byType(TextField), name);
  await tester.pumpAndSettle();
  await tapVisible(tester, find.descendant(of: find.byType(InkWell), matching: find.text(name)).last);
}

void main() {
  setUpAll(loadFonts);

  test('bỏ dấu tiếng Việt, cả dấu gõ rời', () {
    expect(plain(' ĐẬU Phụ '), 'dau phu');
    expect(plain('Sữa tươi không đường'), 'sua tuoi khong duong');
    expect(plain('ca\u0300 chua'), 'ca chua');
  });

  test('số kiểu Việt Nam', () {
    expect([for (final n in <num>[1000, 1.5, 0.25, 1234567, 150.0]) formatNumber(n)], ['1.000', '1,5', '0,25', '1.234.567', '150']);
    expect([for (final t in ['1.000', '1000', '1,5', '1.5', '0.125', '1.234,5', ' 12 ']) parseNumber(t)], [1000, 1000, 1.5, 1.5, 0.125, 1234.5, 12]);
    expect([for (final t in ['', 'abc', '-1', '1,2,3', '1e5']) parseNumber(t)], everyElement(isNull));
  });

  test('nút cộng trừ nhảy theo nấc, số lẻ ngoài nấc về nấc gần nhất', () {
    const d = Ladder.days;
    expect([d.up(0), d.up(14), d.up(30), d.up(90), d.up(365), d.up(3650)], [1, 16, 40, 120, 390, 3650]);
    expect([d.down(1), d.down(2), d.down(21), d.down(120), d.down(365)], [null, 1, 20, 90, 360]);
    expect([Ladder.amount.up(150), Ladder.amount.up(200), Ladder.amount.down(155), Ladder.amount.down(10)], [160, 250, 150, null]);
  });

  test('bỏ số ngày của một nơi thì các nơi khác còn nguyên', () {
    const life = ShelfLife(days: {Place.cool: 1, Place.freezer: 60});
    expect(life.withDays(Place.cool, null).toJson(), {'needsExpiry': true, 'days': {'cool': null, 'freezer': 60, 'pantry': null}});
    expect(life.withDays(Place.pantry, 3).describe(), 'ngăn mát 1 ngày, ngăn đá 60 ngày, kệ bếp 3 ngày');
    expect(const ShelfLife(needsExpiry: false).describe(), 'không cần hạn');
  });

  testWidgets('người thường không thấy mục danh mục', (tester) async {
    usePhone(tester);
    final server = FakeServer();
    await openApp(tester, server: server);
    await openTab(tester, 'Gia đình');
    expect(find.text('Danh mục thực phẩm'), findsNothing);
  });

  testWidgets('ba mục của danh mục, món ẩn có nhãn, g và ml không bấm được', (tester) async {
    usePhone(tester);
    await openCatalog(tester, adminServer());
    expect(find.text('Thịt bò thăn'), findsOneWidget);
    expect(find.text('Đang ẩn'), findsOneWidget);
    await expectTouchTargets(tester);
    await tester.tap(find.text('Loại'));
    await tester.pumpAndSettle();
    expect(find.text('Mát 3 · Đá 120 ngày'), findsOneWidget);
    expect(find.text('Không cần hạn'), findsOneWidget);
    await tester.tap(find.text('Đơn vị'));
    await tester.pumpAndSettle();
    expect(find.text('1 kg = 1.000 g'), findsOneWidget);
    await tester.tap(find.text('Đơn vị gốc').first);
    await tester.pumpAndSettle();
    expect(find.text('Sửa đơn vị'), findsNothing);
    await expectTouchTargets(tester);
  });

  testWidgets('tìm không dấu; không có thì thêm luôn với tên vừa gõ', (tester) async {
    usePhone(tester);
    await openCatalog(tester, adminServer());
    await tester.enterText(find.byType(TextField), 'thit ba');
    await tester.pump();
    expect(find.text('Thịt ba chỉ'), findsOneWidget);
    expect(find.text('Cá lóc'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Su hào');
    await tester.pump();
    expect(find.text('Không có “Su hào”'), findsOneWidget);
    await tester.tap(find.text('Thêm thực phẩm'));
    await tester.pumpAndSettle();
    expect(find.text('Thực phẩm mới'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Su hào'), findsOneWidget);
  });

  testWidgets('sửa thực phẩm: gửi đúng loại, đơn vị, quy đổi, số ngày riêng', (tester) async {
    usePhone(tester);
    final sent = <Map<String, dynamic>>[];
    await openCatalog(tester, adminServer(sent: sent));
    await _openFood(tester, 'Hành tây');
    expect(find.text('150 g'), findsOneWidget);
    await tapVisible(tester, find.byTooltip('Tăng lượng quy đổi'));
    await tapVisible(tester, find.text('Đặt riêng'));
    await tapVisible(tester, find.byTooltip('Giảm số ngày Kệ bếp'));
    expect(find.text('Không gợi ý'), findsOneWidget);
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(sent.single, {
      'call': 'PUT /admin/foods/9', 'name': 'Hành tây', 'categoryId': 1, 'unitId': 6, 'conversion': {'kind': 'mass', 'factor': 160.0}, //
      'own': {'needsExpiry': true, 'days': {'cool': 3, 'freezer': 300, 'pantry': null}}, 'tip': '',
    });
    expect(find.text('Đã lưu Hành tây'), findsOneWidget);
  });

  testWidgets('bật Không cần hạn dùng thì ẩn số ngày; đổi sang đơn vị khối lượng thì không gửi quy đổi', (tester) async {
    usePhone(tester);
    final sent = <Map<String, dynamic>>[];
    await openCatalog(tester, adminServer(sent: sent));
    await _openFood(tester, 'Hành tây');
    await tapVisible(tester, find.widgetWithText(ChoicePill, 'kg'));
    expect(find.textContaining('bằng khoảng'), findsNothing);
    await tapVisible(tester, find.text('Đặt riêng'));
    await tapVisible(tester, find.text('Không cần hạn dùng'));
    expect(find.text('Ngăn mát'), findsNothing);
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect([sent.single['unitId'], sent.single['conversion'], (sent.single['own'] as Map)['needsExpiry']], [2, null, false]);
  });

  testWidgets('đang dùng thì chỉ có nút Ẩn; chưa dùng thì xóa được sau khi hỏi lại', (tester) async {
    usePhone(tester);
    final sent = <Map<String, dynamic>>[];
    await openCatalog(tester, adminServer(sent: sent));
    await _openFood(tester, 'Hành tây');
    expect(find.text('Xóa thực phẩm này'), findsNothing);
    await tapVisible(tester, find.text('Ẩn thực phẩm này'));
    expect(sent.last, {'call': 'PUT /admin/foods/9/hidden', 'hidden': true});
    await _openFood(tester, 'Cà chua');
    await tapVisible(tester, find.text('Xóa thực phẩm này'));
    await tester.tap(find.text('Giữ lại'));
    await tester.pumpAndSettle();
    expect(sent.length, 1);
    await tapVisible(tester, find.text('Xóa thực phẩm này'));
    await tester.tap(find.text('Xóa hẳn'));
    await tester.pumpAndSettle();
    expect(sent.last, {'call': 'DELETE /admin/foods/10'});
    expect(find.text('Đã xóa Cà chua'), findsOneWidget);
  });

  testWidgets('món đang ẩn thì hiện lại được', (tester) async {
    usePhone(tester);
    final sent = <Map<String, dynamic>>[];
    await openCatalog(tester, adminServer(sent: sent));
    await _openFood(tester, 'Sườn non');
    await tapVisible(tester, find.text('Hiện lại'));
    expect(sent.single['hidden'], false);
  });

  testWidgets('thêm đơn vị: đọc lại số vừa gõ, chặn hệ số bằng 0', (tester) async {
    usePhone(tester);
    final sent = <Map<String, dynamic>>[];
    await openCatalog(tester, adminServer(sent: sent), 'Đơn vị');
    await tester.tap(find.text('Thêm đơn vị'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Tên đơn vị'), 'tạ');
    await tapVisible(tester, find.widgetWithText(ChoicePill, 'Khối lượng'));
    const factor = '1 đơn vị bằng bao nhiêu g';
    await tester.enterText(field(factor), '0');
    await tapVisible(tester, find.text('Lưu'));
    expect(find.textContaining('lớn hơn 0'), findsOneWidget);
    expect(sent, isEmpty);
    await tester.enterText(field(factor), '100.000');
    await tester.pump();
    expect(find.text('1 tạ = 100.000 g'), findsOneWidget);
    await tapVisible(tester, find.text('Lưu'));
    expect(sent.single, {'call': 'POST /admin/units', 'name': 'tạ', 'kind': 'mass', 'factor': 100000.0});
  });

  testWidgets('đơn vị đang dùng chỉ đổi được tên', (tester) async {
    usePhone(tester);
    final sent = <Map<String, dynamic>>[];
    await openCatalog(tester, adminServer(sent: sent), 'Đơn vị');
    await tester.tap(find.text('1 kg = 1.000 g'));
    await tester.pumpAndSettle();
    expect(find.byType(ChoicePill), findsNothing);
    await tester.enterText(field('Tên đơn vị'), 'ký');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(sent.single, {'call': 'PUT /admin/units/2', 'name': 'ký', 'kind': 'mass', 'factor': 1000.0});
  });

  testWidgets('trùng tên báo ngay ô tên, cuộn lên cho thấy; gõ lại thì lỗi mất', (tester) async {
    usePhone(tester, height: 640);
    final server = adminServer()..on['PUT /admin/foods/9'] = (_) => errorResponse(409, 'duplicate', 'Đã có “Cà chua” trong danh mục', field: 'name');
    await openCatalog(tester, server);
    await _openFood(tester, 'Hành tây');
    await tester.enterText(field('Tên thực phẩm'), 'cà chua');
    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Đã có “Cà chua” trong danh mục').hitTestable(), findsOneWidget);
    await tester.enterText(field('Tên thực phẩm'), 'cà chua bi');
    await tester.pump();
    expect(find.text('Đã có “Cà chua” trong danh mục'), findsNothing);
  });

  testWidgets('mất mạng lúc Lưu: giữ nguyên chỗ đang nhập, có mạng bấm lại là xong; bấm hai lần chỉ gửi một', (tester) async {
    usePhone(tester);
    final sent = <Map<String, dynamic>>[];
    final server = adminServer(sent: sent);
    await openCatalog(tester, server, 'Loại');
    await tester.tap(find.text('Thêm loại'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Tên loại'), 'Đồ uống');
    server.offline = true;
    await tapVisible(tester, find.text('Lưu'));
    expect(find.textContaining('Không kết nối được'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Đồ uống'), findsOneWidget);
    server.offline = false;
    final save = tester.getCenter(find.text('Lưu'));
    await tester.tapAt(save);
    await tester.tapAt(save);
    await tester.pumpAndSettle();
    expect(sent.length, 1);
    expect(find.text('Đã lưu Đồ uống'), findsOneWidget);
  });

  testWidgets('vừa bị bỏ quyền thì nói rõ, thử lại được', (tester) async {
    usePhone(tester);
    final server = adminServer();
    final works = server.on['GET /admin/catalog']!;
    server.on['GET /admin/catalog'] = (_) => errorResponse(403, 'not_admin', 'Chỉ quản trị viên làm được việc này');
    await openCatalog(tester, server);
    expect(find.text('Chỉ quản trị viên làm được việc này'), findsOneWidget);
    server.on['GET /admin/catalog'] = works;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Thịt bò thăn'), findsOneWidget);
  });

  // Tràn bố cục tự báo lỗi. Tên dài hết cỡ, chữ to, màn hẹp, màn ngang.
  for (final (width, height, scale) in [(320.0, 568.0, 1.0), (320.0, 568.0, 2.0), (390.0, 844.0, 2.0), (844.0, 390.0, 1.3)]) {
    testWidgets('không tràn: ${width.toInt()}x${height.toInt()}, chữ x$scale', (tester) async {
      usePhone(tester, width: width, height: height, textScale: scale);
      final data = catalogJson();
      ((data['foods'] as List)[8] as Map)['name'] = 'Hành tây tím hữu cơ Đà Lạt loại một đóng túi lưới năm trăm gam của nhà vườn ${'x' * 5}';
      ((data['categories'] as List)[0] as Map)['name'] = 'Rau củ quả tươi sống theo mùa của các vùng miền';
      ((data['units'] as List)[7] as Map)..['name'] = 'thùng xốp giữ lạnh'..['hidden'] = true;
      await openCatalog(tester, adminServer(catalog: data));
      await expectTouchTargets(tester);
      await tapVisible(tester, find.textContaining('Hành tây tím'));
      await tapVisible(tester, find.text('Đặt riêng'));
      await tapVisible(tester, find.byTooltip('Tăng số ngày Kệ bếp'));
      await expectTouchTargets(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      for (final (tab, row) in [('Loại', 'Rau củ quả tươi sống theo mùa của các vùng miền'), ('Đơn vị', 'thùng xốp giữ lạnh')]) {
        await tapVisible(tester, find.descendant(of: find.byType(SegmentedTabs), matching: find.text(tab)));
        await tapVisible(tester, find.text(row));
        await expectTouchTargets(tester);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }
}
