import 'dart:async';

import 'package:di_cho_thong_minh/data/catalog.dart';
import 'package:di_cho_thong_minh/data/dates.dart';
import 'package:di_cho_thong_minh/data/fridge.dart';
import 'package:di_cho_thong_minh/data/home_store.dart';
import 'package:di_cho_thong_minh/ui/buttons.dart';
import 'package:di_cho_thong_minh/ui/inputs.dart';
import 'package:di_cho_thong_minh/ui/panels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

final _today = dayOf(kToday);
Finder _amount() => find.descendant(of: find.byType(AmountField), matching: find.byType(TextField));
String _amountText(WidgetTester t) => t.widget<TextField>(_amount()).controller!.text;
Finder _search() => find.descendant(of: find.byType(SearchField).hitTestable(), matching: find.byType(TextField));

/// Mọi tên món đang hiện, từ trên xuống.
List<String> _names(WidgetTester t) => [for (final r in t.widgetList<ListRow>(find.byType(ListRow).hitTestable())) r.title];

void main() {
  setUpAll(loadFonts);

  group('quy tắc', () {
    test('FR-09, BR-04: quá hạn 1 ngày, hết hôm nay, còn 3 và còn 4 ngày với ngưỡng 3', () {
      Freshness at(int left, [int warn = 3]) => Freshness.of(addDays(_today, left), _today, warn);
      expect([at(-1), at(0), at(3), at(4)], [Freshness.expired, Freshness.expiring, Freshness.expiring, Freshness.fresh]);
      expect([at(1, 1), at(2, 1), at(14, 14), at(15, 14)], [Freshness.expiring, Freshness.fresh, Freshness.expiring, Freshness.fresh]);
      expect(Freshness.of(null, _today, 3), Freshness.none);
    });

    test('chữ ghi hạn, qua cuối năm vẫn đúng', () {
      String at(int left) => expiryText(addDays(_today, left), _today);
      expect([at(-2), at(0), at(5), at(14), at(15), at(365)], ['Quá hạn 2 ngày', 'Hết hạn hôm nay', 'Còn 5 ngày', 'Còn 14 ngày', 'Hạn 11/1', 'Hạn 27/12/2027']);
      expect(formatDay(parseDay('2027-01-02')), '2027-01-02');
    });

    test('BR-09, BR-10: hạn gợi ý theo nơi cất', () {
      const life = ShelfLife(days: {Place.cool: 3});
      expect(estimateExpiry(life, Place.cool, _today), DateTime(2026, 12, 30));
      expect(estimateExpiry(life, Place.pantry, _today), isNull);
      expect(estimateExpiry(const ShelfLife(needsExpiry: false, days: {Place.cool: 3}), Place.cool, _today), isNull);
    });

    test('nấc cộng trừ và lượng điền sẵn theo đơn vị', () {
      final c = Catalog.fromJson(catalogJson());
      final [g, kg, _, _, qua, ...] = c.units;
      expect([g.firstAmount, kg.firstAmount, qua.firstAmount], [500, 1, 1]);
      expect([g.up(500), g.up(120), g.down(120), g.down(50)], [550, 150, 100, null]);
      expect([kg.up(0.3), kg.up(1), kg.down(1), kg.down(0.5)], [0.5, 1.5, 0.5, null]);
      expect([qua.up(1.5), qua.down(1.5), qua.down(1)], [2, 1, null]);
    });

    test('BR-02: đổi đơn vị của món', () {
      final c = Catalog.fromJson(catalogJson());
      final onion = c.foodOf(9), egg = c.foodOf(7);
      final [g, kg, ml, _, qua, cu, ...] = c.units;
      expect(convertAmount(onion, 500, g, kg), 0.5);
      expect(convertAmount(onion, 2, cu, g), 300);
      expect(convertAmount(egg, 2, qua, g), isNull);
      expect(convertAmount(onion, 100, g, ml), isNull);
    });

    testWidgets('qua nửa đêm thì ngày đổi theo, máy ngủ dậy cũng vậy', (tester) async {
      var now = DateTime(2026, 12, 31, 23, 59, 50);
      final today = Today(() => now);
      addTearDown(today.dispose);
      now = DateTime(2027, 1, 1, 0, 0, 1);
      await tester.pump(const Duration(seconds: 12));
      expect(today.value, DateTime(2027));
      now = DateTime(2027, 1, 5, 8);
      today.check();
      expect(today.value, DateTime(2027, 1, 5));
    });
  });

  group('xem, tìm, lọc', () {
    testWidgets('chia bốn nhóm, hết hạn trước đứng trước, hạn đoán có nhãn ước tính', (tester) async {
      usePhone(tester, height: 1100);
      await openFridge(tester, fridgeServer());
      for (final t in ['Quá hạn (1)', 'Sắp hết hạn (3)', 'Còn hạn (2)', 'Không ghi hạn (1)', 'Quá hạn 1 ngày', 'Hết hạn hôm nay', '1.200 g', '1,5 kg']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(_names(tester), ['Thịt ba chỉ', 'Sữa tươi không đường', 'Thịt bò thăn', 'Thịt gà ta', 'Trứng gà', 'Cá lóc', 'Hành tây']);
      expect(find.text('ước tính'), findsNWidgets(4));
      await expectTouchTargets(tester);
    });

    testWidgets('FR-08: gõ "thit bo" ra thịt bò; xóa chữ thì hiện lại hết', (tester) async {
      usePhone(tester, height: 1100);
      await openFridge(tester, fridgeServer());
      await tester.enterText(_search(), 'thit bo');
      await tester.pumpAndSettle();
      expect(_names(tester), ['Thịt bò thăn']);
      await tester.tap(find.byTooltip('Xóa chữ đang tìm'));
      await tester.pumpAndSettle();
      expect(_names(tester), hasLength(7));
      await tester.enterText(_search(), 'xyz');
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy món nào'), findsOneWidget);
      await tester.tap(find.text('Bỏ hết bộ lọc'));
      await tester.pumpAndSettle();
      expect(_names(tester), hasLength(7));
    });

    testWidgets('lọc theo nơi cất, hạn dùng và nhiều loại cùng lúc', (tester) async {
      usePhone(tester, height: 1100);
      await openFridge(tester, fridgeServer());
      await tester.tap(find.widgetWithText(ChoicePill, 'Ngăn đá'));
      await tester.pumpAndSettle();
      expect(_names(tester), ['Thịt gà ta', 'Cá lóc']);
      await tester.tap(find.widgetWithText(ChoicePill, 'Tất cả'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Lọc'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoicePill, 'Thịt'));
      await tester.tap(find.widgetWithText(ChoicePill, 'Trứng, sữa, đậu'));
      await tester.pumpAndSettle();
      expect(find.text('Xem 5 món'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoicePill, 'Sắp hết hạn'));
      await tester.pumpAndSettle();
      await expectTouchTargets(tester);
      await tester.tap(find.text('Xem 3 món'));
      await tester.pumpAndSettle();
      expect(_names(tester), ['Sữa tươi không đường', 'Thịt bò thăn', 'Thịt gà ta']);
      expect(find.byTooltip('Lọc, đang bật'), findsOneWidget);
    });

    testWidgets('ngưỡng của nhà đổi thì nhóm đổi theo', (tester) async {
      usePhone(tester, height: 1100);
      await openFridge(tester, fridgeServer(household: householdJson()..['warnDays'] = 1));
      expect(find.text('Sắp hết hạn (1)'), findsOneWidget);
      expect(find.text('Còn hạn (4)'), findsOneWidget);
    });

    testWidgets('NFR-06: tìm trong 1.000 dòng dưới 1 giây', (tester) async {
      usePhone(tester);
      final items = [for (var i = 0; i < 1000; i++) itemJson(i + 1, i % 10 + 1, i + 1, 1, left: i % 40 - 5)];
      await openFridge(tester, fridgeServer(fridge: fridgeJson(items: items)));
      final watch = Stopwatch()..start();
      await tester.enterText(_search(), 'thit bo');
      await tester.pump();
      watch.stop();
      debugPrint('Tìm trong 1.000 dòng: ${watch.elapsedMilliseconds} ms');
      expect(_names(tester).toSet(), {'Thịt bò thăn'});
      expect(watch.elapsedMilliseconds, lessThan(1000));
    });

    testWidgets('chưa tải được thì báo và thử lại; tải rồi mới mất mạng thì vẫn xem được đồ cũ', (tester) async {
      usePhone(tester, height: 1100);
      final server = fridgeServer();
      final load = server.on['GET /household/data']!;
      server.on['GET /household/data'] = (_) => errorResponse(500, 'server_error', 'Máy chủ gặp lỗi');
      await openFridge(tester, server);
      expect(find.text('Chưa tải được tủ lạnh'), findsOneWidget);
      server.on['GET /household/data'] = load;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text('Thịt bò thăn'), findsOneWidget);
      server.offline = true;
      await openTab(tester, 'Đi chợ');
      await openTab(tester, 'Tủ lạnh');
      expect(find.textContaining('Đây là đồ tải từ lần trước'), findsOneWidget);
      expect(find.text('Thịt bò thăn'), findsOneWidget);
    });

    testWidgets('bị xóa khỏi gia đình thì về màn chưa có nhà', (tester) async {
      usePhone(tester);
      final server = fridgeServer();
      await openFridge(tester, server);
      server.me = snapshot();
      server.on['GET /household/data'] = (_) => errorResponse(403, 'no_household', 'Bạn không còn trong gia đình nào');
      await openTab(tester, 'Đi chợ');
      expect(find.text('Tạo gia đình'), findsWidgets);
    });
  });

  group('cất đồ', () {
    Future<void> openStore(WidgetTester tester, FakeServer server) async {
      await openFridge(tester, server);
      await tester.tap(find.text('Cất đồ vào tủ'));
      await tester.pumpAndSettle();
    }

    testWidgets('FR-20: món quen đứng trước, điền sẵn lần trước, cất nhiều món một lần', (tester) async {
      usePhone(tester, height: 1100);
      final sent = <Map<String, dynamic>>[];
      final usual = [{'foodId': 9, 'quantity': 3, 'unitId': 6, 'location': 'pantry'}, {'foodId': 1, 'quantity': 700, 'unitId': 1, 'location': 'freezer'}];
      await openStore(tester, fridgeServer(fridge: fridgeJson(usual: usual), sent: sent));
      expect(_names(tester), ['Hành tây', 'Thịt bò thăn', 'Trứng gà', 'Cà chua', 'Sữa tươi không đường', 'Thịt ba chỉ']);
      expect(find.text('Kệ bếp · hạn 28/12 ước tính'), findsOneWidget);
      expect(tester.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, 'Chạm vào món để chọn')).onPressed, isNull);
      await tester.tap(find.byTooltip('Thêm Hành tây'));
      await tester.tap(find.text('Thịt bò thăn'));
      await tester.tap(find.byTooltip('Thêm Cà chua'));
      await tester.tap(find.byTooltip('Thêm Trứng gà'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Tăng Trứng gà'));
      await tester.tap(find.byTooltip('Giảm Hành tây'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Tăng Cà chua'));
      await tester.pumpAndSettle();
      await expectTouchTargets(tester);
      expect([for (final t in ['2 củ', '700 g', '2 quả', '550 g']) find.text(t).evaluate().length], [1, 1, 1, 1]);
      await tester.tap(find.text('Cất 4 món vào tủ'));
      await tester.pumpAndSettle();
      expect(sent.single['items'], [
        {'foodId': 9, 'quantity': 2, 'unitId': 6, 'location': 'pantry'},
        {'foodId': 1, 'quantity': 700, 'unitId': 1, 'location': 'freezer'},
        {'foodId': 10, 'quantity': 550, 'unitId': 1, 'location': 'cool'},
        {'foodId': 7, 'quantity': 2, 'unitId': 5, 'location': 'cool'},
      ]);
      expect(find.text('Đã cất 4 món vào tủ'), findsOneWidget);
      expect(find.text('Tìm món'), findsNothing);
    });

    testWidgets('bớt hết nấc thì bỏ chọn; quay lại khi đang chọn dở thì hỏi', (tester) async {
      usePhone(tester);
      await openStore(tester, fridgeServer());
      await tester.tap(find.byTooltip('Thêm Trứng gà'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Bỏ các món đã chọn?'), findsOneWidget);
      await tester.tap(find.text('Chọn tiếp'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Giảm Trứng gà'));
      await tester.pumpAndSettle();
      expect(find.text('Chạm vào món để chọn'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Tìm trong tủ'), findsOneWidget);
    });

    testWidgets('mất mạng lúc cất: giữ nguyên các món, gửi lại cùng một mã; đổi món thì mã mới', (tester) async {
      usePhone(tester);
      final sent = <Map<String, dynamic>>[];
      final server = fridgeServer(sent: sent);
      final keys = <Object?>[];
      server.on['POST /household/fridge'] = (body) {
        keys.add(body['requestId']);
        throw http.ClientException('đứt mạng');
      };
      await openStore(tester, server);
      await tester.tap(find.byTooltip('Thêm Trứng gà'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('Cất 1 món vào tủ'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Không kết nối được máy chủ'), findsOneWidget);
      }
      await tester.tap(find.byTooltip('Tăng Trứng gà'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cất 1 món vào tủ'));
      await tester.pumpAndSettle();
      expect(keys[0], keys[1]);
      expect(keys[2], isNot(keys[0]));
      server.on.remove('POST /household/fridge');
      await tester.tap(find.text('Cất 1 món vào tủ'));
      await tester.pumpAndSettle();
      expect(sent.single['requestId'], keys[2]);
    });

    testWidgets('bấm hai lần liền chỉ gửi một lần', (tester) async {
      usePhone(tester);
      final sent = <Map<String, dynamic>>[];
      await openStore(tester, fridgeServer(sent: sent));
      await tester.tap(find.byTooltip('Thêm Trứng gà'));
      await tester.pumpAndSettle();
      final button = tester.getCenter(find.text('Cất 1 món vào tủ'));
      await tester.tapAt(button);
      await tester.tapAt(button);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(button);
      await tester.pumpAndSettle();
      expect(sent, hasLength(1));
    });

    testWidgets('món vừa bị ẩn khỏi danh mục thì bỏ khỏi phần chọn, món khác còn nguyên', (tester) async {
      usePhone(tester);
      final server = fridgeServer();
      await openStore(tester, server);
      await tester.tap(find.byTooltip('Thêm Trứng gà'));
      await tester.tap(find.byTooltip('Thêm Thịt bò thăn'));
      await tester.pumpAndSettle();
      final less = catalogJson();
      (less['foods'] as List).removeWhere((f) => (f as Map)['id'] == 7);
      server.on['GET /household/data'] = (_) => jsonResponse({'data': fridgeJson(catalog: less)});
      server.on['POST /household/fridge'] = (_) => errorResponse(409, 'food_gone', 'Có món không còn trong danh mục.');
      await tester.tap(find.text('Cất 2 món vào tủ'));
      await tester.pumpAndSettle();
      expect(find.text('Có món không còn trong danh mục.'), findsOneWidget);
      expect(find.text('Cất 1 món vào tủ'), findsOneWidget);
    });

    testWidgets('BR-14: tìm không ra thì thêm món riêng, phải chọn loại, thêm xong là được chọn luôn', (tester) async {
      usePhone(tester, height: 1000);
      final server = fridgeServer();
      Map<String, dynamic>? made;
      server.on['POST /household/foods'] = (body) {
        made = body;
        return jsonResponse({'data': {'existed': false, 'food': {'id': 50, 'name': body['name'], 'art': null, 'categoryId': body['categoryId'], 'unitId': body['unitId'], 'location': 'cool', 'isPrivate': true, 'hidden': false, 'own': null, 'conversions': <Object>[]}}}, 201);
      };
      await openStore(tester, server);
      await tester.enterText(_search(), 'rau dền');
      await tester.pumpAndSettle();
      expect(find.text('Không có “rau dền”'), findsOneWidget);
      await tester.tap(find.text('Thêm “Rau dền”'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thêm món này'));
      await tester.pumpAndSettle();
      expect(find.text('Chọn loại để app gợi ý hạn dùng'), findsOneWidget);
      expect(made, isNull);
      final sheet = find.byType(BottomSheet);
      await tester.tap(find.descendant(of: sheet, matching: find.text('Rau củ')));
      await tester.tap(find.descendant(of: sheet, matching: find.text('bó')));
      await tester.pumpAndSettle();
      await expectTouchTargets(tester);
      await tester.tap(find.text('Thêm món này'));
      await tester.pumpAndSettle();
      expect(made, {'name': 'Rau dền', 'categoryId': 1, 'unitId': 7});
      expect(find.text('Đã thêm Rau dền, chỉ nhà mình thấy'), findsOneWidget);
      expect(_names(tester).first, 'Rau dền');
      expect(find.text('1 bó'), findsOneWidget);
      expect(find.text('Cất 1 món vào tủ'), findsOneWidget);
    });

    testWidgets('món đang ẩn không chọn được; trùng tên hẳn thì không mời thêm', (tester) async {
      usePhone(tester);
      await openStore(tester, fridgeServer());
      await tester.enterText(_search(), 'suon non');
      await tester.pumpAndSettle();
      expect(_names(tester), isEmpty);
      await tester.enterText(_search(), 'ca loc');
      await tester.pumpAndSettle();
      expect(_names(tester), ['Cá lóc']);
      expect(find.textContaining('Thêm “'), findsNothing);
      await tester.enterText(_search(), 'cá');
      await tester.pumpAndSettle();
      expect(find.text('Thêm “Cá”'), findsOneWidget);
    });

    testWidgets('bàn phím mở thì nút cất vẫn nằm trên bàn phím', (tester) async {
      usePhone(tester);
      await openStore(tester, fridgeServer());
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(PrimaryButton).hitTestable()).bottom, lessThanOrEqualTo(844 - 300));
    });
  });

  group('sửa và lấy ra', () {
    Future<void> openItem(WidgetTester tester, FakeServer server, String name) async {
      usePhone(tester, height: 1000);
      await openFridge(tester, server);
      await tapVisible(tester, find.text(name));
    }

    testWidgets('FR-07: sửa số lượng, đổi đơn vị thì số đổi theo và đổi lại không lệch', (tester) async {
      final sent = <Map<String, dynamic>>[];
      await openItem(tester, fridgeServer(sent: sent), 'Thịt bò thăn');
      expect(_amountText(tester), '200');
      await tester.enterText(_amount(), '1.250');
      await tester.pumpAndSettle();
      Future<void> unit(String name) async {
        await tester.tap(find.descendant(of: find.byType(AmountField), matching: find.byType(InkWell)).at(1));
        await tester.pumpAndSettle();
        await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text(name)));
        await tester.pumpAndSettle();
      }

      await unit('kg');
      expect(_amountText(tester), '1,25');
      await unit('quả');
      expect(_amountText(tester), '1,25', reason: 'thịt không quy đổi được sang quả');
      await unit('g');
      expect(_amountText(tester), '1.250');
      await unit('kg');
      await expectTouchTargets(tester);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(sent.single, {'call': 'PUT /household/fridge/3', 'version': 1, 'quantity': 1.25, 'unitId': 2, 'location': 'cool', 'expiresOn': '2026-12-29', 'estimated': true});
      expect(find.text('Đã lưu Thịt bò thăn'), findsOneWidget);
    });

    testWidgets('BR-01: số lượng 0 hoặc trống thì không lưu', (tester) async {
      final sent = <Map<String, dynamic>>[];
      await openItem(tester, fridgeServer(sent: sent), 'Thịt bò thăn');
      for (final bad in ['0', '', ',,']) {
        await tester.enterText(_amount(), bad);
        await tester.tap(find.text('Lưu'));
        await tester.pumpAndSettle();
        expect(find.text('Số lượng phải lớn hơn 0'), findsOneWidget, reason: bad);
      }
      expect(sent, isEmpty);
      await tester.tap(find.byTooltip('Tăng số lượng'));
      await tester.pumpAndSettle();
      expect(find.text('Số lượng phải lớn hơn 0'), findsNothing);
      expect(_amountText(tester), '50');
    });

    testWidgets('BR-09: đổi nơi cất thì tính lại hạn từ hôm nay, quay về thì đúng hạn cũ', (tester) async {
      final sent = <Map<String, dynamic>>[];
      await openItem(tester, fridgeServer(sent: sent), 'Thịt bò thăn');
      expect(find.text('T3 29/12'), findsOneWidget);
      await tester.tap(find.text('Ngăn đá'));
      await tester.pumpAndSettle();
      expect(find.text('T2 26/4'), findsOneWidget); // 27/12 + 120 ngày
      expect(find.text('Ước tính theo loại và nơi cất'), findsOneWidget);
      await tester.tap(find.text('Kệ bếp'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa có gợi ý hạn cho nơi cất này'), findsOneWidget);
      await tester.tap(find.text('Ngăn mát'));
      await tester.pumpAndSettle();
      expect(find.text('T3 29/12'), findsOneWidget);
    });

    testWidgets('hạn đã nhập được giữ khi đổi nơi cất; đã chọn không ghi hạn thì không tự điền lại', (tester) async {
      final sent = <Map<String, dynamic>>[];
      await openItem(tester, fridgeServer(sent: sent), 'Thịt bò thăn');
      await tester.tap(find.byTooltip('Muộn hơn một ngày'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ngăn đá'));
      await tester.pumpAndSettle();
      expect(find.text('T4 30/12'), findsOneWidget);
      expect(find.text('Hạn đã nhập'), findsOneWidget);
      await tester.tap(find.text('Không ghi hạn'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ngăn mát'));
      await tester.pumpAndSettle();
      expect(find.text('Thêm hạn'), findsOneWidget);
      await tester.tap(find.text('Thêm hạn'));
      await tester.pumpAndSettle();
      expect(find.text('T3 29/12'), findsOneWidget); // cất 26/12, mát 3 ngày
      await tester.tap(find.text('Không ghi hạn'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect([sent.single['expiresOn'], sent.single['estimated']], [null, false]);
    });

    testWidgets('bấm vào ngày thì mở lịch để chọn hạn trên bao bì', (tester) async {
      final sent = <Map<String, dynamic>>[];
      await openItem(tester, fridgeServer(sent: sent), 'Thịt bò thăn');
      await tester.tap(find.text('T3 29/12'));
      await tester.pumpAndSettle();
      expect(find.text('Chọn hạn dùng'), findsOneWidget);
      await tester.tap(find.text('31'));
      await tester.tap(find.text('Chọn'));
      await tester.pumpAndSettle();
      expect(find.text('T5 31/12'), findsOneWidget);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect([sent.single['expiresOn'], sent.single['estimated']], ['2026-12-31', false]);
    });

    testWidgets('hai người cùng sửa: báo vừa thay đổi, hiện số mới, lưu lại được', (tester) async {
      final server = fridgeServer();
      final versions = <Object?>[];
      server.on['PUT /household/fridge/3'] = (body) {
        versions.add(body['version']);
        if (body['version'] == 1) return errorResponse(409, 'changed', 'Món này vừa được sửa ở máy khác.');
        return jsonResponse({'data': fridgeJson(items: fullFridge())});
      };
      await openItem(tester, server, 'Thịt bò thăn');
      server.on['GET /household/data'] = (_) => jsonResponse({'data': fridgeJson(items: [itemJson(3, 1, 80, 1, left: 1, version: 2)])});
      await tester.enterText(_amount(), '150');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Món này vừa được sửa ở máy khác.'), findsOneWidget);
      expect(_amountText(tester), '80');
      await tester.enterText(_amount(), '50');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(versions, [1, 2]);
      expect(find.text('Đã lưu Thịt bò thăn'), findsOneWidget);
    });

    testWidgets('người khác đã lấy món ra thì đóng màn sửa và nói rõ', (tester) async {
      final server = fridgeServer();
      server.on['PUT /household/fridge/3'] = (_) => errorResponse(404, 'item_gone', 'Món này không còn trong tủ');
      await openItem(tester, server, 'Thịt bò thăn');
      server.on['GET /household/data'] = (_) => jsonResponse({'data': fridgeJson()});
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Món này không còn trong tủ'), findsOneWidget);
      expect(find.text('Tủ chưa có gì'), findsOneWidget);
    });

    testWidgets('FR-07: bỏ đi rồi hoàn tác; quá 10 giây thì hết nút hoàn tác', (tester) async {
      final sent = <Map<String, dynamic>>[];
      await openItem(tester, fridgeServer(sent: sent), 'Thịt bò thăn');
      Future<void> discard() async {
        await tester.tap(find.text('Lấy ra khỏi tủ'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Bỏ đi'));
        await tester.pumpAndSettle();
      }

      await discard();
      expect(sent.single, {'call': 'POST /household/fridge/3/out', 'reason': 'discarded', 'version': 1});
      expect(find.text('Thịt bò thăn: bỏ đi'), findsOneWidget);
      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(sent.last['call'], 'POST /household/fridge/undo/77');
      expect(find.text('Đã đưa Thịt bò thăn trở lại tủ'), findsOneWidget);
      await tapVisible(tester, find.text('Thịt bò thăn'));
      await discard();
      await tester.pump(const Duration(seconds: 8));
      expect(find.text('Hoàn tác'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Hoàn tác'), findsNothing);
    });

    testWidgets('mất mạng lúc hoàn tác thì được bấm thử lại', (tester) async {
      final sent = <Map<String, dynamic>>[];
      final server = fridgeServer(sent: sent);
      await openItem(tester, server, 'Thịt bò thăn');
      await tester.tap(find.text('Lấy ra khỏi tủ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đã dùng'));
      await tester.pumpAndSettle();
      server.offline = true;
      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      server.offline = false;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(sent.last['call'], 'POST /household/fridge/undo/77');
      expect(find.text('Đã đưa Thịt bò thăn trở lại tủ'), findsOneWidget);
    });

    test('câu trả lời cũ về muộn không đè lên thay đổi mới', () async {
      final slow = Completer<http.Response>();
      final server = fridgeServer(fridge: fridgeJson());
      final store = HomeStore(server.api, MemoryLocalStore(), owner: '1-1');
      server.on['GET /household/data'] = (_) => slow.future;
      final reading = store.refresh();
      await store.undo(1);
      expect(store.fridge!.items, isEmpty);
      slow.complete(jsonResponse({'data': fridgeJson(items: fullFridge())}));
      await reading;
      expect(store.fridge!.items, isEmpty);
    });
  });

  group('ngưỡng nhắc hạn', () {
    testWidgets('chủ hộ đổi được từ 1 đến 14 ngày', (tester) async {
      usePhone(tester);
      final server = fridgeServer();
      Object? days;
      server.on['PUT /household/warn-days'] = (body) {
        days = body['warnDays'];
        return jsonResponse({'data': snapshot(household: householdJson()..['warnDays'] = days)});
      };
      await openApp(tester, server: server);
      await openTab(tester, 'Gia đình');
      await tapVisible(tester, find.text('Nhắc hết hạn'));
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byTooltip('Giảm số ngày'));
        await tester.pump();
      }
      expect(tester.widget<QuantityStepper>(find.byType(QuantityStepper)).onMinus, isNull);
      await expectTouchTargets(tester);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(days, 1);
      expect(find.text('Trước 1 ngày'), findsOneWidget);
    });

    testWidgets('thành viên chỉ xem', (tester) async {
      usePhone(tester);
      await openApp(tester, server: FakeServer(me: snapshot(household: householdJson(isOwner: false))));
      await openTab(tester, 'Gia đình');
      await tapVisible(tester, find.text('Nhắc hết hạn'));
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Trước 3 ngày, chủ hộ đổi được'), findsOneWidget);
    });
  });

  // Tên dài nhất, số lớn nhất, máy hẹp nhất, chữ to gấp đôi: tràn là kiểm thử tự báo lỗi.
  for (final (width, height) in [(320.0, 568.0), (390.0, 844.0), (844.0, 390.0)]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('không tràn: ${width.toInt()}x${height.toInt()}, chữ x$scale', (tester) async {
        usePhone(tester, width: width, height: height, textScale: scale);
        final catalog = catalogJson();
        (catalog['foods'] as List).cast<Map<String, dynamic>>()[0]['name'] = 'Thịt bò thăn nội nhập khẩu loại đặc biệt cắt miếng dày ướp sẵn gia vị nhà làm rồi';
        (catalog['units'] as List).cast<Map<String, dynamic>>()[0]['name'] = 'khay lớn hai ngăn 20';
        final items = [itemJson(1, 1, 1000000, 1, left: -400), ...fullFridge().skip(1)];
        await openFridge(tester, fridgeServer(fridge: fridgeJson(items: items, catalog: catalog, usual: [{'foodId': 1, 'quantity': 999999.5, 'unitId': 1, 'location': 'cool'}])));
        await expectTouchTargets(tester);
        final long = find.textContaining('Thịt bò thăn nội');
        for (var i = 0; i < 20 && long.evaluate().isEmpty; i++) {
          await tester.drag(find.byType(CustomScrollView).hitTestable().last, const Offset(0, -80)); // chỉ những dòng gần chỗ đang xem mới được dựng
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(long.first);
        await tester.pumpAndSettle();
        await tester.tapAt(tester.getTopLeft(long.first) + const Offset(8, 8)); // tên dài hơn cả phần nhìn thấy nên không bấm vào giữa
        await tester.pumpAndSettle();
        expect(find.byTooltip('Quay lại'), findsOneWidget);
        await expectTouchTargets(tester);
        await tester.tap(find.byTooltip('Quay lại'));
        await tester.pumpAndSettle();
        await tapVisible(tester, find.byTooltip('Lọc'));
        await tapVisibleIn(tester, find.textContaining('Xem '));
        await tester.tap(find.text('Cất đồ vào tủ'));
        await tester.pumpAndSettle();
        await tapVisible(tester, find.byTooltip(RegExp('Thêm Thịt bò')));
        await expectTouchTargets(tester);
        expect(tester.takeException(), isNull);
      });
    }
  }
}

Future<void> tapVisibleIn(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}
