import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:di_cho_thong_minh/data/dates.dart';
import 'package:di_cho_thong_minh/data/fridge.dart';
import 'package:di_cho_thong_minh/data/home_store.dart';
import 'package:di_cho_thong_minh/data/local_store.dart';
import 'package:di_cho_thong_minh/data/session.dart';
import 'package:di_cho_thong_minh/data/shopping.dart';
import 'package:di_cho_thong_minh/ui/buttons.dart';
import 'package:di_cho_thong_minh/ui/inputs.dart';
import 'package:di_cho_thong_minh/ui/panels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'shop_server.dart';
import 'support.dart';

final _today = dayOf(kToday);
Finder _amount() => find.descendant(of: find.byType(AmountField), matching: find.byType(TextField));
Finder _tickOf(String name) => find.byTooltip('Đánh dấu đã mua $name');

List<String> _names(WidgetTester t) => [for (final r in t.widgetList<ListRow>(find.byType(ListRow).hitTestable())) r.title];

Future<void> _openList(WidgetTester tester, FakeServer server, {String name = 'Đi chợ cuối tuần', LocalStore? local}) async {
  usePhone(tester, height: 1200);
  await openApp(tester, server: server, local: local);
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
}

/// Qua lúc món vừa chạm còn đứng yên, và chờ gửi xong.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

Future<void> _tick(WidgetTester tester, String name) async {
  await tester.tap(_tickOf(name));
  await _settle(tester);
}

void main() {
  setUpAll(loadFonts);

  group('các danh sách', () {
    testWidgets('đang mua và nháp ở trên, danh sách cũ ở Trước đây', (tester) async {
      usePhone(tester);
      final server = ShopServer(lists: [
        weekendList(),
        listJson(2, 'Đồ ăn sáng', 'draft', [shopItem(21, 8, 4, 8)], startsOn: '2026-12-29'),
        listJson(3, 'Đi chợ tuần trước', 'done', [shopItem(31, 8, 4, 8)], startsOn: '2026-12-20', endsOn: '2026-12-26'),
        listJson(4, 'Mua đồ nướng', 'cancelled', [], startsOn: '2026-12-18'),
      ]);
      await openApp(tester, server: server);
      for (final t in ['CN 27/12 · đã mua 1/5', 'T3 29/12 · 1 món', '20/12 đến 26/12 · 1 món', 'T6 18/12 · 0 món', 'Trước đây', 'Đang mua', 'Nháp', 'Hoàn thành', 'Đã hủy']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(_names(tester), ['Đi chợ cuối tuần', 'Đồ ăn sáng', 'Đi chợ tuần trước', 'Mua đồ nướng']);
      await expectTouchTargets(tester);
    });

    testWidgets('FR-03, NFR-03: tạo danh sách, tên chạy theo ngày, chọn món ngay rồi về danh sách', (tester) async {
      usePhone(tester, height: 1000);
      final server = ShopServer(lists: []);
      await openApp(tester, server: server);
      await tester.tap(find.text('Tạo danh sách'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Đi chợ 27/12'), findsOneWidget);
      await tester.tap(find.text('29'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Đi chợ 29/12'), findsOneWidget);
      await expectTouchTargets(tester);
      await tester.tap(find.text('Chọn món'));
      await tester.pumpAndSettle();
      expect(find.text('Thêm món'), findsOneWidget);
      for (final name in ['Trứng gà', 'Thịt bò thăn', 'Cà chua', 'Sữa tươi không đường', 'Thịt ba chỉ']) {
        await tester.tap(find.byTooltip('Thêm $name'));
        await tester.pump();
      }
      await tester.tap(find.text('Thêm 5 món'));
      await tester.pumpAndSettle();
      expect(server.sent[0], containsPair('startsOn', '2026-12-29'));
      expect(server.sent[0], containsPair('endsOn', '2026-12-29'));
      expect(find.text('Đi chợ 29/12'), findsOneWidget);
      expect(find.text('T3 29/12 · Nháp'), findsOneWidget);
      expect(_names(tester), ['Cà chua', 'Thịt bò thăn', 'Thịt ba chỉ', 'Trứng gà', 'Sữa tươi không đường']);
      expect(find.text('Đã thêm 5 món'), findsOneWidget);
      await expectTouchTargets(tester);
    });

    testWidgets('cả tuần là từ hôm nay tới 6 ngày sau; tên tự đặt thì được giữ; để trống thì báo', (tester) async {
      usePhone(tester, height: 1000);
      final server = ShopServer(lists: []);
      await openApp(tester, server: server);
      await tester.tap(find.text('Tạo danh sách'));
      await tester.pumpAndSettle();
      await tester.enterText(field('Tên danh sách'), ' ');
      await tester.tap(find.text('Chọn món'));
      await tester.pumpAndSettle();
      expect(find.text('Nhập tên danh sách'), findsOneWidget);
      await tester.enterText(field('Tên danh sách'), 'Đồ Tết');
      await tester.tap(find.text('Cả tuần'));
      await tester.pumpAndSettle();
      expect(find.text('Từ hôm nay 27/12 đến T7 2/1'), findsOneWidget);
      await tester.tap(find.text('Chọn món'));
      await tester.pumpAndSettle();
      expect(server.sent.single..remove('requestId'), {'call': 'POST /household/lists', 'name': 'Đồ Tết', 'startsOn': '2026-12-27', 'endsOn': '2027-01-02'});
    });

    testWidgets('mất mạng lúc tạo: báo lỗi, bấm lại không thành hai danh sách', (tester) async {
      usePhone(tester, height: 1000);
      final server = ShopServer(lists: [])..cut = Cut.after;
      await openApp(tester, server: server);
      await tester.tap(find.text('Tạo danh sách'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chọn món'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Không kết nối được máy chủ'), findsOneWidget);
      await tester.tap(find.text('Chọn món'));
      await tester.pumpAndSettle();
      expect(server.lists, hasLength(1));
      expect(find.text('Chạm vào món để chọn'), findsOneWidget);
    });
  });

  group('chọn món và sửa nháp', () {
    Map<String, dynamic> draft() => listJson(2, 'Đồ ăn sáng', 'draft', [shopItem(21, 8, 4, 8), shopItem(22, 1, 500, 1)]);

    testWidgets('FR-03: tủ còn 200 g thịt thì hiện Nhà còn 200 g; món đã ghi, món từng mua cũng nói rõ', (tester) async {
      final server = ShopServer(
        lists: [draft()],
        items: [itemJson(1, 1, 200, 1, left: 2), itemJson(2, 7, 6, 5, left: 4), itemJson(3, 10, 300, 1, left: -1)],
        usual: [{'foodId': 10, 'quantity': 300, 'unitId': 1, 'location': 'cool'}],
      );
      await _openList(tester, server, name: 'Đồ ăn sáng');
      await tester.tap(find.text('Thêm món'));
      await tester.pumpAndSettle();
      final hints = {for (final r in tester.widgetList<ListRow>(find.byType(ListRow).hitTestable())) r.title: r.subtitle};
      expect(hints, {
        'Cà chua': 'Lần trước 300 g', // cà chua trong tủ đã quá hạn nên không tính là còn
        'Trứng gà': 'Nhà còn 6 quả',
        'Thịt bò thăn': 'Đã ghi · Nhà còn 200 g',
        'Sữa tươi không đường': 'Đã ghi',
        'Thịt ba chỉ': null,
      });
    });

    test('nhà còn bao nhiêu: cộng khi quy đổi được, tách khi không, theo đơn vị hay dùng', () {
      final f = Fridge.fromJson(fridgeJson(items: [itemJson(1, 1, 200, 1), itemJson(2, 1, 1, 2), itemJson(3, 1, 2, 5), itemJson(4, 1, 9, 1, left: -1), itemJson(5, 1, 3, 5, left: 0), itemJson(6, 9, 300, 1), itemJson(7, 9, 2, 6)]));
      expect(f.stockText(f.catalog.foodOf(1), _today), 'Nhà còn 1.200 g, 5 quả');
      expect(f.stockText(f.catalog.foodOf(9), _today), 'Nhà còn 4 củ'); // 1 củ hành tây = 150 g
      expect(f.stockText(f.catalog.foodOf(2), _today), isNull);
    });

    testWidgets('BR-01: sửa một dòng; số lượng 0 thì báo lỗi, không lưu; đổi đơn vị thì số đổi theo', (tester) async {
      final server = ShopServer(lists: [draft()]);
      await _openList(tester, server, name: 'Đồ ăn sáng');
      await tester.tap(find.text('Thịt bò thăn'));
      await tester.pumpAndSettle();
      await expectTouchTargets(tester);
      await tester.enterText(_amount(), '0');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Số lượng phải lớn hơn 0'), findsOneWidget);
      expect(server.sent, isEmpty);
      await tester.enterText(_amount(), '1.500');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoicePill, 'kg'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(server.sent.single, {'call': 'PUT /household/lists/2/items/22', 'version': 1, 'quantity': 1.5, 'unitId': 2});
      expect(find.text('1,5 kg'), findsOneWidget);
    });

    testWidgets('người khác vừa sửa dòng đó: hiện số mới, lưu lại được', (tester) async {
      final server = ShopServer(lists: [draft()]);
      await _openList(tester, server, name: 'Đồ ăn sáng');
      await tester.tap(find.text('Thịt bò thăn'));
      await tester.pumpAndSettle();
      server.itemsOf(2)[1].addAll({'quantity': 800, 'version': 2});
      await tester.enterText(_amount(), '600');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Món này vừa được sửa ở máy khác.'), findsOneWidget);
      expect(tester.widget<TextField>(_amount()).controller!.text, '800');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(server.itemsOf(2)[1]['version'], 3);
    });

    testWidgets('bỏ một dòng rồi hoàn tác', (tester) async {
      final server = ShopServer(lists: [draft()]);
      await _openList(tester, server, name: 'Đồ ăn sáng');
      await tester.tap(find.text('Thịt bò thăn'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bỏ khỏi danh sách'));
      await tester.pumpAndSettle();
      expect(_names(tester), ['Sữa tươi không đường']);
      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(_names(tester), ['Thịt bò thăn', 'Sữa tươi không đường']);
      expect(find.text('500 g'), findsOneWidget);
    });

    testWidgets('BR-07: bắt đầu mua thì hiện vòng tròn; danh sách trống thì chưa có nút đó', (tester) async {
      final server = ShopServer(lists: [draft()]);
      await _openList(tester, server, name: 'Đồ ăn sáng');
      expect(find.byType(TickCircle), findsNothing);
      await tester.tap(find.text('Bắt đầu mua'));
      await tester.pumpAndSettle();
      expect(find.byType(TickCircle), findsNWidgets(2));
      expect(find.text('Chạm vào vòng tròn khi mua xong món'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await _openList(tester, ShopServer(lists: [listJson(5, 'Trống', 'draft', [])]), name: 'Trống');
      expect(find.text('Chưa có món nào'), findsOneWidget);
      expect(find.text('Bắt đầu mua'), findsNothing);
    });

    testWidgets('đổi tên, xóa rồi hoàn tác', (tester) async {
      final server = ShopServer(lists: [draft()]);
      await _openList(tester, server, name: 'Đồ ăn sáng');
      await tester.tap(find.byTooltip('Tùy chọn danh sách'));
      await tester.pumpAndSettle();
      await expectTouchTargets(tester);
      await tester.enterText(field('Tên danh sách'), 'Bữa sáng');
      await tester.tap(find.text('Lưu tên'));
      await tester.pumpAndSettle();
      expect(find.text('Bữa sáng'), findsOneWidget);
      await tester.tap(find.byTooltip('Tùy chọn danh sách'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa danh sách'));
      await tester.pumpAndSettle();
      expect(find.text('Đã xóa Bữa sáng'), findsOneWidget);
      expect(find.text('Chưa có danh sách nào'), findsOneWidget);
      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(find.text('Đã lấy lại Bữa sáng'), findsOneWidget);
      expect(find.text('CN 27/12 · 2 món'), findsOneWidget);
    });
  });

  group('đi mua', () {
    testWidgets('FR-05: một chạm là xong, đủ số cần mua, cất chỗ quen, hạn gợi ý; món xuống phần đã mua', (tester) async {
      final server = ShopServer(usual: [{'foodId': 1, 'quantity': 700, 'unitId': 1, 'location': 'freezer'}]);
      await _openList(tester, server);
      expect(find.text('Đã mua 1/5', findRichText: true), findsOneWidget);
      expect(find.text('Còn 4 món'), findsOneWidget);
      await expectTouchTargets(tester);
      await _tick(tester, 'Thịt bò thăn');
      final mark = (server.sent.single['marks'] as List).single as Map;
      expect({for (final k in ['action', 'itemId', 'day', 'quantity', 'location', 'expiresOn', 'estimated', 'price']) k: mark[k]}, {
        'action': 'buy', 'itemId': 13, 'day': '2026-12-27', 'quantity': 500, 'location': 'freezer', 'expiresOn': '2027-04-26', 'estimated': true, 'price': null, //
      });
      expect(find.text('Đã mua Thịt bò thăn, cất vào Ngăn đá'), findsOneWidget);
      expect(find.text('Đã mua 2/5', findRichText: true), findsOneWidget);
      expect(_names(tester), ['Cà chua', 'Hành tây', 'Thịt gà ta']);
      await tester.tap(find.text('Đã mua 2 món'));
      await tester.pumpAndSettle();
      expect(find.text('12 quả'), findsOneWidget); // thực mua 12, không phải 10
      expect(find.text('42.000 đ'), findsOneWidget);
      await expectTouchTargets(tester);
      expect(server.total(1), 500);
    });

    testWidgets('bấm hai lần liền không đánh dấu nhầm món vừa dồn lên', (tester) async {
      final server = ShopServer();
      await _openList(tester, server);
      final at = tester.getCenter(_tickOf('Cà chua'));
      for (var i = 0; i < 4; i++) {
        await tester.tapAt(at);
        await tester.pump(const Duration(milliseconds: 90));
      }
      await _settle(tester);
      expect(server.sent, hasLength(1));
      expect(_names(tester).first, 'Hành tây');
      await _tick(tester, 'Hành tây');
      expect(server.items, hasLength(2));
    });

    testWidgets('BR-13: chạm lại vòng tròn là bỏ đánh dấu, tủ về như trước', (tester) async {
      final server = ShopServer(items: [itemJson(1, 1, 200, 1, left: 2)]);
      await _openList(tester, server);
      await _tick(tester, 'Thịt bò thăn');
      expect(server.total(1), 700);
      await tester.tap(find.text('Đã mua 2 món'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Bỏ đánh dấu Thịt bò thăn'));
      await _settle(tester);
      expect(server.total(1), 200);
      expect(find.text('Đã bỏ đánh dấu Thịt bò thăn'), findsOneWidget);
      expect(_names(tester), contains('Thịt bò thăn'));
    });

    testWidgets('ghi số thực mua, nơi cất, giá; rồi bấm Sửa để ghi lại', (tester) async {
      final server = ShopServer();
      await _openList(tester, server);
      await tester.tap(find.text('Cà chua'));
      await tester.pumpAndSettle();
      expect(find.text('Cần mua 500 g'), findsOneWidget);
      expect(find.text('T4 30/12'), findsOneWidget);
      await expectTouchTargets(tester);
      await tester.enterText(_amount(), '0');
      await tester.tap(find.text('Đã mua, cất vào tủ'));
      await tester.pumpAndSettle();
      expect(find.text('Số lượng phải lớn hơn 0'), findsOneWidget);
      await tester.enterText(_amount(), '650');
      await tester.tap(find.widgetWithText(ChoicePill, 'Kệ bếp'));
      await tester.enterText(find.descendant(of: find.byType(MoneyField), matching: find.byType(TextField)), '25000');
      await tester.pumpAndSettle();
      expect(find.text('25.000'), findsOneWidget);
      expect(find.text('T2 28/12'), findsOneWidget);
      await tester.tap(find.text('Đã mua, cất vào tủ'));
      await _settle(tester);
      expect(server.itemsOf(1)[0]['bought'], containsPair('quantity', 650));
      expect(server.itemsOf(1)[0]['bought'], containsPair('price', 25000));
      expect(server.items.single, containsPair('location', 'pantry'));
      await _tick(tester, 'Hành tây');
      await tester.tap(find.text('Sửa'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Tăng số lượng'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await _settle(tester);
      expect(server.total(9), 4);
      final marks = [for (final s in server.sent) ...(s['marks'] as List).cast<Map<String, dynamic>>()];
      expect([for (final m in marks) m['action']], ['buy', 'buy', 'edit']);
      expect(marks[2]['key'], marks[1]['key']);
    });

    testWidgets('món đã lấy hết khỏi tủ: chỉ sửa được số đã mua và giá', (tester) async {
      final server = ShopServer(lists: [listJson(1, 'Đi chợ cuối tuần', 'shopping', [shopItem(15, 7, 10, 5, bought: boughtJson(12, location: null))])]);
      await _openList(tester, server);
      expect(find.text('Đã mua đủ. Bấm Hoàn thành để kết thúc.'), findsOneWidget);
      await tester.tap(find.text('Đã mua 1 món'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trứng gà'));
      await tester.pumpAndSettle();
      expect(find.textContaining('đã được lấy hết khỏi tủ'), findsOneWidget);
      expect(find.text('Nơi cất'), findsNothing);
      await tester.tap(find.text('Bỏ đánh dấu'));
      await _settle(tester);
      expect(server.itemsOf(1).single['bought'], isNull);
    });

    testWidgets('bỏ một món khỏi danh sách đang mua', (tester) async {
      final server = ShopServer();
      await _openList(tester, server);
      await tester.tap(find.text('Cà chua'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bỏ khỏi danh sách'));
      await tester.pumpAndSettle();
      expect(server.itemsOf(1), hasLength(4));
      expect(find.text('Đã bỏ Cà chua'), findsOneWidget);
    });

    testWidgets('hoàn thành khi còn món thì hỏi lại; xong thì chỉ xem được', (tester) async {
      final server = ShopServer();
      await _openList(tester, server);
      await tester.tap(find.text('Hoàn thành'));
      await tester.pumpAndSettle();
      expect(find.text('Còn 4 món chưa mua. Hoàn thành rồi thì không sửa được nữa.'), findsOneWidget);
      await tester.tap(find.text('Mua tiếp'));
      await tester.pumpAndSettle();
      expect(server.sent, isEmpty);
      await tester.tap(find.text('Hoàn thành'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hoàn thành').last);
      await tester.pumpAndSettle();
      expect(find.text('Đã hoàn thành Đi chợ cuối tuần'), findsOneWidget);
      await tester.tap(find.text('Đi chợ cuối tuần'));
      await tester.pumpAndSettle();
      expect(find.text('Danh sách đã hoàn thành, chỉ xem được.'), findsOneWidget);
      expect(find.text('Chưa mua 4 món'), findsOneWidget);
      expect(find.byType(TickCircle), findsNothing);
      expect(find.byType(PrimaryButton).hitTestable(), findsNothing);
      expect(find.byTooltip('Tùy chọn danh sách'), findsNothing);
      await tester.tap(find.text('Cà chua'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('hủy danh sách đang mua: nhắc món đã mua vẫn trong tủ, không có nút xóa', (tester) async {
      final server = ShopServer();
      await _openList(tester, server);
      await tester.tap(find.byTooltip('Tùy chọn danh sách'));
      await tester.pumpAndSettle();
      expect(find.text('Xóa danh sách'), findsNothing);
      await tester.tap(find.text('Hủy danh sách'));
      await tester.pumpAndSettle();
      expect(find.text('Món đã mua vẫn nằm trong tủ. Danh sách đã hủy chỉ xem được.'), findsOneWidget);
      await tester.tap(find.text('Hủy danh sách').last);
      await tester.pumpAndSettle();
      expect(server.list(1)['status'], 'cancelled');
      expect(find.text('Đã hủy Đi chợ cuối tuần'), findsOneWidget);
    });

    testWidgets('màn danh sách mở qua đêm: hạn gợi ý tính từ ngày mới', (tester) async {
      var now = DateTime(2026, 12, 27, 23, 59);
      usePhone(tester, height: 1200);
      final server = ShopServer();
      await openApp(tester, server: server, now: () => now);
      await tester.tap(find.text('Đi chợ cuối tuần'));
      await tester.pumpAndSettle();
      now = DateTime(2026, 12, 28, 0, 1);
      await tester.pump(const Duration(minutes: 2));
      await _tick(tester, 'Cà chua');
      final mark = (server.sent.single['marks'] as List).single as Map;
      expect([mark['day'], mark['expiresOn']], ['2026-12-28', '2026-12-31']);
    });

    testWidgets('người khác xóa danh sách trong lúc đang xem', (tester) async {
      final server = ShopServer(lists: [listJson(2, 'Đồ ăn sáng', 'draft', [shopItem(21, 8, 4, 8)])]);
      await _openList(tester, server, name: 'Đồ ăn sáng');
      server.lists.clear();
      await tester.fling(find.text('Sữa tươi không đường'), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(find.text('Danh sách này không còn nữa'), findsOneWidget);
      await tester.tap(find.byTooltip('Quay lại'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa có danh sách nào'), findsOneWidget);
    });
  });

  group('mất mạng', () {
    testWidgets('NFR-05: mất mạng vẫn đánh dấu; tắt app mở lại vẫn còn; có mạng thì gửi đúng một lần', (tester) async {
      final server = ShopServer(), local = MemoryLocalStore();
      await _openList(tester, server, local: local);
      server.offline = true;
      await _tick(tester, 'Cà chua');
      await _tick(tester, 'Thịt bò thăn');
      expect(find.text('Đang mất mạng. Cứ đánh dấu tiếp, app sẽ gửi khi có mạng.'), findsOneWidget);
      expect(find.text('Đã mua 3/5', findRichText: true), findsOneWidget);

      // Tắt hẳn app rồi mở lại, vẫn chưa có mạng.
      await tester.pumpWidget(const SizedBox());
      await openApp(tester, server: server, local: local);
      await tester.pumpAndSettle();
      expect(find.text('CN 27/12 · đã mua 3/5'), findsOneWidget);
      expect(find.textContaining('2 món đã đánh dấu đang chờ gửi'), findsOneWidget);
      await openTab(tester, 'Tủ lạnh');
      expect(find.textContaining('2 món vừa đánh dấu ở danh sách mua sẽ vào tủ khi có mạng'), findsOneWidget);
      expect(server.items, isEmpty);

      // Có mạng lại: app tự gửi, không cần bấm gì.
      server.offline = false;
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect([server.total(10), server.total(1)], [500, 500]);
      expect(find.textContaining('khi có mạng'), findsNothing);
      expect(find.text('Cà chua'), findsOneWidget);
      expect((jsonDecode(local.saved['marks']!) as Map)['marks'], isEmpty);
    });

    test('NFR-05: ngắt mạng 10 lần ở đủ lúc khác nhau, 0 lần sai lệch', () async {
      final random = Random(5);
      for (var round = 0; round < 10; round++) {
        final server = ShopServer(), local = MemoryLocalStore();
        final session = Session(server.api, MemoryTokenStore('the'), local);
        await session.start();
        HomeStore open() => HomeStore(server.api, local, owner: '1-1');
        var store = open();
        await store.start();
        final expected = <int, double>{};
        ShoppingItem item(int id) => store.listOf(1)!.items.firstWhere((i) => i.id == id);
        // Mỗi vòng 12 lần bấm, đứt mạng xen kẽ trước và sau khi máy chủ làm xong; giữa chừng tắt app mở lại.
        for (var step = 0; step < 12; step++) {
          if (step % 3 == round % 3) server.cut = Cut.values[(round + step) % 2];
          server.offline = step >= 4 && step < 7;
          final i = item(11 + random.nextInt(4));
          final now = i.bought;
          if (now == null) {
            final q = 1.0 + random.nextInt(900);
            final usual = store.usualPurchase(i, _today);
            store.buy(i, Purchase(quantity: q, place: usual.place, expiresOn: usual.expiresOn, estimated: usual.estimated), _today);
            expected[i.foodId] = q;
          } else if (random.nextBool()) {
            store.unbuy(i, _today);
            expected.remove(i.foodId);
          } else {
            store.editPurchase(i, Purchase(quantity: now.quantity + 1, place: now.place, expiresOn: now.expiresOn, estimated: now.estimated), _today);
            expected[i.foodId] = now.quantity + 1;
          }
          if (random.nextBool()) await Future<void>.delayed(Duration.zero);
          if (step == 5) {
            await Future<void>.delayed(Duration.zero);
            store.dispose();
            store = open();
            await store.start();
          }
        }
        server
          ..offline = false
          ..cut = null;
        await store.refreshQuietly();
        await store.refresh();
        expect({for (final i in server.items) i['foodId']: i['quantity']}, expected, reason: 'vòng $round');
        expect(server.items, hasLength(expected.length), reason: 'vòng $round có dòng bị cộng đôi');
        expect({for (final i in store.listOf(1)!.items) if (i.bought != null && i.id != 15) i.foodId: i.bought!.quantity}, expected);
        expect([store.waiting, store.notices], [0, isEmpty]);
        store.dispose();
      }
    });

    testWidgets('máy chủ đã lưu mà app không nghe được trả lời: gửi lại vẫn chỉ cộng một lần', (tester) async {
      final server = ShopServer();
      await _openList(tester, server);
      server.cut = Cut.after;
      await _tick(tester, 'Cà chua');
      expect(find.textContaining('Đang mất mạng'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(server.sent, hasLength(2));
      expect(server.total(10), 500);
      expect(find.textContaining('Đang mất mạng'), findsNothing);
    });

    testWidgets('Minh mua trước lúc Lan mất mạng: tủ cộng một lần, Lan được báo và tắt lời báo được', (tester) async {
      final server = ShopServer(), local = MemoryLocalStore();
      await _openList(tester, server, local: local);
      server.offline = true;
      await _tick(tester, 'Cà chua');
      server.itemsOf(1)[0]['bought'] = boughtJson(400);
      server.items.add(itemJson(50, 10, 400, 1, left: 3));
      server.offline = false;
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Cà chua: Minh đã đánh dấu trước rồi, tủ chỉ cộng một lần.'), findsOneWidget);
      expect(server.total(10), 400);
      await expectTouchTargets(tester);
      await tester.tap(find.text('Đã hiểu'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Minh đã đánh dấu trước'), findsNothing);
      expect((jsonDecode(local.saved['marks']!) as Map)['notices'], isEmpty);
    });

    testWidgets('danh sách bị hoàn thành ở máy khác lúc mất mạng: nhắc cất vào tủ; đã tự bỏ đánh dấu thì không nhắc', (tester) async {
      final server = ShopServer();
      await _openList(tester, server);
      server.offline = true;
      await _tick(tester, 'Cà chua');
      await _tick(tester, 'Hành tây');
      await tester.tap(find.text('Đã mua 3 món'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Bỏ đánh dấu Hành tây'));
      await _settle(tester);
      server.list(1)['status'] = 'done';
      server.offline = false;
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(find.text('Cà chua: Danh sách đã hoàn thành nên không sửa được nữa. Nếu đã mua thì bạn cất món này vào tủ nhé.'), findsOneWidget);
      expect(find.textContaining('Hành tây:'), findsNothing);
    });

    testWidgets('bấm Hoàn thành lúc mất mạng thì báo, danh sách vẫn đang mua; có mạng thì gửi món trước rồi mới đóng', (tester) async {
      final server = ShopServer(lists: [listJson(1, 'Đi chợ cuối tuần', 'shopping', [shopItem(11, 10, 500, 1)])]);
      await _openList(tester, server);
      server.offline = true;
      await _tick(tester, 'Cà chua');
      await tester.tap(find.text('Hoàn thành'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Không kết nối được máy chủ'), findsOneWidget);
      server.offline = false;
      await tester.tap(find.text('Hoàn thành'));
      await tester.pumpAndSettle();
      expect([for (final s in server.sent) s['call']], ['POST /household/marks', 'PUT /household/lists/1/status']);
      expect(server.total(10), 500);
    });

    testWidgets('mở app lúc không có sóng thì thấy ngay danh sách và tủ lần trước', (tester) async {
      usePhone(tester);
      final server = ShopServer(items: [itemJson(1, 1, 200, 1, left: 2)]), local = MemoryLocalStore();
      await openApp(tester, server: server, local: local);
      await tester.pumpWidget(const SizedBox());
      server.on['GET /me'] = (_) => Completer<http.Response>().future; // sóng yếu: chờ mãi không trả lời
      server.on['GET /household/data'] = (_) => Completer<http.Response>().future;
      await openApp(tester, server: server, local: local);
      expect(find.text('Đi chợ cuối tuần'), findsOneWidget);
      await tester.pump(const Duration(seconds: 11));
      expect(find.textContaining('Đây là danh sách tải từ lần trước'), findsOneWidget);
      await openTab(tester, 'Tủ lạnh');
      expect(find.text('Thịt bò thăn'), findsOneWidget);
      await openTab(tester, 'Gia đình');
      expect(find.text('Nhà mình'), findsOneWidget);
      server.on.clear(); // có sóng lại
      await tester.pump(const Duration(seconds: 45));
      await tester.pumpAndSettle();
    });

    testWidgets('dữ liệu trên máy hỏng hoặc của người khác thì bỏ, không làm hỏng app', (tester) async {
      usePhone(tester);
      final local = MemoryLocalStore()..saved.addAll({'me': '{', 'home': '{"owner":"1-1","data":{"lists":3}}', 'marks': '{"owner":"9-9","marks":[{}],"notices":[]}'});
      await openApp(tester, server: ShopServer(), local: local);
      await tester.pumpAndSettle();
      expect(find.text('CN 27/12 · đã mua 1/5'), findsOneWidget);
    });

    testWidgets('đăng xuất khi còn món chưa gửi thì hỏi trước; đăng xuất xong máy không còn gì', (tester) async {
      final server = ShopServer(), local = MemoryLocalStore();
      await _openList(tester, server, local: local);
      server.offline = true;
      await _tick(tester, 'Cà chua');
      await tester.tap(find.byTooltip('Quay lại'));
      await tester.pumpAndSettle();
      await openTab(tester, 'Gia đình');
      await tapVisible(tester, find.text('Đăng xuất'));
      expect(find.textContaining('1 món đã đánh dấu ở danh sách mua chưa gửi được'), findsOneWidget);
      await tester.tap(find.text('Vẫn đăng xuất'));
      await tester.pumpAndSettle();
      expect(find.text('Đăng nhập'), findsWidgets);
      await tester.pump(const Duration(seconds: 60));
      expect(local.saved, isEmpty);
    });

    test('phiên hết hạn lúc đang có món chờ gửi: đăng nhập lại đúng người đó thì gửi tiếp', () async {
      final server = ShopServer(), local = MemoryLocalStore(), token = MemoryTokenStore('the');
      final session = Session(server.api, token, local);
      await session.start();
      var store = HomeStore(server.api, local, owner: '1-1');
      await store.start();
      final marks = server.fallback;
      server.fallback = (key, body) => key.contains('marks') ? errorResponse(401, 'signed_out', 'Bạn đăng nhập lại nhé') : marks!(key, body);
      final item = store.listOf(1)!.items.first;
      store.buy(item, store.usualPurchase(item, _today), _today);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(session.stage, Stage.signedOut);
      store.dispose();
      expect(local.saved.keys, ['marks']);
      server.fallback = marks;
      server.on['POST /auth/login'] = (_) => jsonResponse({'data': {'token': 'moi'}});
      await session.login('lan@example.com', 'matkhau123');
      final other = HomeStore(server.api, local, owner: '2-1');
      await other.start();
      expect(other.waiting, 0, reason: 'người khác đăng nhập thì không gửi hộ');
      other.dispose();
      store = HomeStore(server.api, local, owner: '1-1');
      await store.start();
      expect(server.total(10), 500);
      store.dispose();
    });
  });

  // Tên dài nhất, số lớn nhất, máy hẹp nhất, chữ to gấp đôi: tràn là kiểm thử tự báo lỗi.
  for (final (width, height) in [(320.0, 568.0), (390.0, 844.0), (844.0, 390.0)]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('không tràn: ${width.toInt()}x${height.toInt()}, chữ x$scale', (tester) async {
        usePhone(tester, width: width, height: height, textScale: scale);
        const long = 'Đi chợ sắm Tết cho cả nhà nội nhà ngoại và mấy cô chú ở xa về ăn cùng ngày mồng một';
        final list = weekendList()..['name'] = long;
        (list['items'] as List).cast<Map<String, dynamic>>()[4]['bought'] = boughtJson(999999.5, price: 999999999);
        final server = ShopServer(lists: [list], items: fullFridge());
        await openApp(tester, server: server);
        await expectTouchTargets(tester);
        await tester.ensureVisible(find.text(long));
        await tester.pumpAndSettle();
        await tester.tapAt(tester.getTopLeft(find.text(long)) + const Offset(8, 8)); // tên dài hơn cả phần nhìn thấy nên không bấm vào giữa
        await tester.pumpAndSettle();
        expect(find.byTooltip('Tùy chọn danh sách'), findsOneWidget);
        await expectTouchTargets(tester);
        if (height < 400 && scale > 1) return expect(tester.takeException(), isNull); // app khóa màn dọc, nằm ngang chữ to thì chỉ cần không vỡ
        await tapVisible(tester, find.byTooltip('Đánh dấu đã mua Cà chua'));
        await _settle(tester);
        await tester.pump(const Duration(seconds: 11)); // thông báo tắt rồi mới bấm tiếp ở chỗ nó che
        await tester.pumpAndSettle();
        await tapVisible(tester, find.text('Đã mua 2 món'));
        await expectTouchTargets(tester);
        await tapVisible(tester, find.text('Trứng gà'));
        expect(find.byType(BottomSheet), findsOneWidget);
        await expectTouchTargets(tester);
        await tester.tap(find.byTooltip('Đóng'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Tùy chọn danh sách'));
        await tester.pumpAndSettle();
        await expectTouchTargets(tester);
        await tester.tap(find.byTooltip('Đóng'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Thêm món'));
        await tester.pumpAndSettle();
        await expectTouchTargets(tester);
        await tester.tap(find.byTooltip('Quay lại'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Quay lại'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tạo danh sách'));
        await tester.pumpAndSettle();
        await expectTouchTargets(tester);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
