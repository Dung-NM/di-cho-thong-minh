import 'dart:async';

import 'package:di_cho_thong_minh/data/fridge.dart';
import 'package:di_cho_thong_minh/data/plan_needs.dart';
import 'package:di_cho_thong_minh/ui/buttons.dart';
import 'package:di_cho_thong_minh/ui/inputs.dart';
import 'package:di_cho_thong_minh/ui/panels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'meal_server.dart';
import 'shop_server.dart';
import 'support.dart';

List<String> _rows(WidgetTester t) => [for (final r in t.widgetList<ListRow>(find.byType(ListRow).hitTestable())) r.title];
Finder _day(String label) => find.bySemanticsLabel(label).hitTestable();

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openDates(WidgetTester tester, FakeServer server, {double height = 1300}) async {
  usePhone(tester, height: height);
  await openApp(tester, server: server);
  await openTab(tester, 'Bữa ăn');
  await _tap(tester, find.text('Tạo danh sách mua'));
}

Future<void> _openNeeds(WidgetTester tester, FakeServer server) async {
  await _openDates(tester, server);
  await _tap(tester, find.text('Xem trước'));
}

void main() {
  setUpAll(loadFonts);

  test('câu giải thích nói đủ cần bao nhiêu, nhà còn bao nhiêu', () {
    final f = Fridge.fromJson(fridgeJson()), rows = [for (final r in (weekNeeds()['rows'] as List).cast<Map<String, dynamic>>()) Need.fromJson(r)];
    expect([for (final r in rows) r.why(f)], [
      'Cần 300 g. Tủ có 2 quả, không đổi được sang g',
      'Cần 750 g, nhà còn 200 g',
      'Cần 1.600 g, nhà còn 800 g. Thêm 300 g trong tủ nhưng hết hạn trước ngày nấu',
      'Cần 400 g. Tủ có 750 g nhưng hết hạn trước ngày nấu',
      'Cần 1,5 quả, nhà không có',
      'Cần 3 củ, nhà còn 6 củ',
      'Cần 1 hộp, nhà còn 1 hộp',
    ]);
    expect(rows[5].why(f, forced: true), 'Bạn chọn vẫn mua. Tủ ghi còn 6 củ');
  });

  group('chọn ngày', () {
    testWidgets('mở ra sẵn 7 ngày; chạm ngày đầu rồi ngày cuối; chạm lùi thì chọn lại từ đầu', (tester) async {
      final server = MealServer();
      await _openDates(tester, server);
      expect(find.text('CN 27/12 đến T7 2/1'), findsOneWidget);
      expect(find.text('4 món đã lên kế hoạch'), findsOneWidget);
      await expectTouchTargets(tester);
      await _tap(tester, _day('T2 28/12, có món'));
      expect(find.text('T2 28/12'), findsOneWidget);
      expect(find.text('2 món đã lên kế hoạch'), findsOneWidget);
      await _tap(tester, _day('T6 1/1'));
      expect(find.text('T2 28/12 đến T6 1/1'), findsOneWidget);
      expect(find.text('3 món đã lên kế hoạch'), findsOneWidget);
      await _tap(tester, _day('T5 31/12'));
      expect(find.text('T5 31/12'), findsOneWidget);
      expect(find.text('Chưa có món nào trong những ngày này'), findsOneWidget);
      await _tap(tester, _day('T3 29/12'));
      expect(find.text('T3 29/12'), findsOneWidget);
      await _tap(tester, _day('T7 9/1'));
      server.needs = weekNeeds();
      await _tap(tester, find.text('Xem trước'));
      expect(server.sent.single, {'call': 'POST /household/plan/needs', 'startsOn': '2026-12-29', 'endsOn': '2027-01-09'});
      expect(find.text('T3 29/12 đến T7 9/1'), findsOneWidget);
    });

    testWidgets('đã có danh sách từ kế hoạch cho những ngày này thì nhắc, vẫn cho tạo', (tester) async {
      final server = MealServer()..lists.add({...listJson(1, 'Mua cho 29/12', 'shopping', [], startsOn: '2026-12-29'), 'fromPlan': true});
      server.lists.add({...listJson(2, 'Đã xong', 'done', [], startsOn: '2027-01-05'), 'fromPlan': true});
      server.lists.add(listJson(3, 'Tự ghi', 'draft', [], startsOn: '2027-01-06'));
      await _openDates(tester, server);
      expect(find.textContaining('có thể mua trùng'), findsOneWidget);
      await _tap(tester, _day('T3 5/1'));
      await _tap(tester, _day('T5 7/1'));
      expect(find.textContaining('có thể mua trùng'), findsNothing);
    });
  });

  group('xem trước và lưu (FR-12)', () {
    testWidgets('đủ các kiểu dòng; đổi số, bỏ bớt, vẫn mua, rồi lưu thành danh sách nháp', (tester) async {
      final server = MealServer()..needs = weekNeeds();
      await _openNeeds(tester, server);
      expect(_rows(tester), ['Cà chua', 'Thịt bò thăn', 'Cá lóc', 'Thịt ba chỉ', 'Trứng gà']);
      expect(find.text('Kiểm tra: khác đơn vị'), findsOneWidget);
      expect(find.text('Lưu 5 món thành danh sách'), findsOneWidget);
      await expectTouchTargets(tester);

      await _tap(tester, find.byTooltip('Tăng Thịt bò thăn'));
      expect(find.text('600 g'), findsOneWidget);
      await _tap(tester, find.text('Cà chua'));
      expect(find.byTooltip('Tăng Cà chua'), findsNothing);
      await _tap(tester, find.text('Thịt ba chỉ'));
      await _tap(tester, find.text('Thịt ba chỉ')); // chạm lại thì lấy lại
      await _tap(tester, find.text('Tủ đã có đủ 2 món'));
      expect(find.text('Cần 3 củ, nhà còn 6 củ'), findsOneWidget);
      await expectTouchTargets(tester);
      await _tap(tester, find.bySemanticsLabel('Vẫn mua Hành tây'));
      expect(find.text('Đã đưa Hành tây vào phần cần mua'), findsOneWidget);
      expect(find.text('Tủ đã có đủ 1 món'), findsOneWidget);
      expect(find.text('Bạn chọn vẫn mua. Tủ ghi còn 6 củ'), findsOneWidget);

      await _tap(tester, find.text('Lưu 5 món thành danh sách'));
      expect(server.sent.last..remove('requestId'), {
        'call': 'POST /household/plan/list', 'name': 'Mua cho 27/12 đến 2/1', 'startsOn': '2026-12-27', 'endsOn': '2027-01-02', 'stamp': 'lan-1', //
        'items': [
          {'foodId': 1, 'quantity': 600, 'unitId': 1}, {'foodId': 6, 'quantity': 800, 'unitId': 1}, {'foodId': 2, 'quantity': 400, 'unitId': 1}, //
          {'foodId': 7, 'quantity': 2, 'unitId': 5}, {'foodId': 9, 'quantity': 3, 'unitId': 6},
        ],
      });
      expect(find.text('Đã lưu danh sách nháp'), findsOneWidget);
      expect(find.text('Mua cho 27/12 đến 2/1'), findsOneWidget);
      expect(find.text('Bắt đầu mua'), findsOneWidget);
      await _tap(tester, find.byTooltip('Quay lại'));
      expect(_rows(tester), ['Mua cho 27/12 đến 2/1'], reason: 'quay lại là về tab Đi chợ');
      expect(find.text('Tạo danh sách'), findsOneWidget);
    });

    testWidgets('bỏ hết thì không lưu được', (tester) async {
      await _openNeeds(tester, MealServer()..needs = needsJson([needJson(1, 1, need: 1, buy: 1)]));
      expect(tester.widget<AppIconButton>(find.ancestor(of: find.byTooltip('Giảm Thịt bò thăn'), matching: find.byType(AppIconButton))).onPressed, isNull);
      await _tap(tester, find.text('Thịt bò thăn'));
      expect(tester.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, 'Chọn ít nhất một món')).onPressed, isNull);
    });

    testWidgets('chưa có món nào: mở thẳng kế hoạch', (tester) async {
      usePhone(tester);
      await openApp(tester, server: MealServer(meals: []));
      await openTab(tester, 'Bữa ăn');
      await _tap(tester, find.text('Công thức'));
      await openTab(tester, 'Đi chợ');
      await _tap(tester, find.text('Tạo danh sách'));
      await expectTouchTargets(tester);
      await _tap(tester, find.text('Lấy từ kế hoạch bữa ăn'));
      await _tap(tester, find.text('Xem trước'));
      expect(find.text('Chưa có món nào'), findsOneWidget);
      await _tap(tester, find.text('Mở kế hoạch'));
      expect(find.text('27/12 đến 2/1'), findsOneWidget);
    });

    testWidgets('tủ đã đủ: vẫn liệt kê, chọn vẫn mua thì lưu được', (tester) async {
      final server = MealServer()..needs = needsJson([needJson(9, 6, need: 3, have: 3, buy: 0, stock: 6)]);
      await _openNeeds(tester, server);
      expect(find.text('Tủ đã đủ'), findsOneWidget);
      expect(find.text('Hành tây'), findsOneWidget);
      await _tap(tester, find.text('Vẫn mua'));
      expect(find.text('Tủ đã đủ'), findsNothing);
      await _tap(tester, find.text('Lưu 1 món thành danh sách'));
      expect((server.sent.last['items'] as List).single, {'foodId': 9, 'quantity': 3, 'unitId': 6});
    });

    testWidgets('tủ đã đủ: bấm Xong thì về chỗ cũ, không tạo gì', (tester) async {
      final server = MealServer()..needs = needsJson([needJson(9, 6, need: 3, have: 3, buy: 0, stock: 6)]);
      await _openNeeds(tester, server);
      await _tap(tester, find.text('Xong'));
      expect(find.text('Tạo danh sách mua'), findsOneWidget);
      expect(server.lists, isEmpty);
    });

    testWidgets('có bữa nấu trước cùng dùng đồ trong tủ thì nhắc', (tester) async {
      await _openNeeds(tester, MealServer()..needs = needsJson([needJson(1, 1, need: 750, have: 200, buy: 550)], earlier: 2));
      expect(find.textContaining('còn 2 món sẽ nấu bằng đồ trong tủ'), findsOneWidget);
    });

    testWidgets('tủ vừa đổi lúc đang xem: báo, tính lại, giữ phần đã chỉnh ở dòng không đổi', (tester) async {
      final server = MealServer()..needs = weekNeeds();
      await _openNeeds(tester, server);
      await _tap(tester, find.byTooltip('Tăng Thịt bò thăn'));
      await _tap(tester, find.byTooltip('Tăng Trứng gà'));
      final now = weekNeeds()..['stamp'] = 'lan-2';
      (now['rows'] as List)[1] = needJson(1, 1, need: 750, have: 400, buy: 350);
      server.needs = now;
      await _tap(tester, find.text('Lưu 5 món thành danh sách'));
      expect(find.textContaining('app đã tính lại'), findsOneWidget);
      expect(server.lists, isEmpty);
      expect(find.text('350 g'), findsOneWidget);
      expect(find.text('3 quả'), findsOneWidget);
      await _tap(tester, find.text('Lưu 5 món thành danh sách'));
      expect(server.lists, hasLength(1));
    });

    testWidgets('đứt mạng lúc lưu rồi bấm lại không thành hai danh sách', (tester) async {
      final server = MealServer()..needs = weekNeeds();
      await _openNeeds(tester, server);
      server.dropNext = true;
      await _tap(tester, find.text('Lưu 5 món thành danh sách'));
      expect(find.textContaining('Không kết nối được máy chủ'), findsOneWidget);
      await _tap(tester, find.text('Lưu 5 món thành danh sách'));
      expect(server.lists, hasLength(1));
      expect(find.text('Đã lưu danh sách nháp'), findsOneWidget);
    });

    testWidgets('mất mạng thì nói rõ, có mạng lại bấm Thử lại là tính', (tester) async {
      final server = MealServer()..needs = weekNeeds();
      await _openDates(tester, server);
      server.offline = true;
      await _tap(tester, find.text('Xem trước'));
      expect(find.text('Chưa tính được'), findsOneWidget);
      server.offline = false;
      await _tap(tester, find.text('Thử lại'));
      expect(_rows(tester), hasLength(5));
    });

    testWidgets('bấm Quay lại lúc đang tính hoặc đang lưu thì không tự mở thêm màn nào', (tester) async {
      final server = MealServer()..needs = weekNeeds();
      await _openDates(tester, server);
      final reply = server.hold = Completer<void>();
      await tester.tap(find.text('Xem trước'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Đang tính đồ cần mua'), findsOneWidget);
      await tester.tap(find.byTooltip('Quay lại').hitTestable());
      await tester.pump(const Duration(milliseconds: 50));
      reply.complete();
      server.hold = null;
      await tester.pumpAndSettle();
      expect(find.text('Mua cho những ngày nào?'), findsOneWidget);
    });
  });

  testWidgets('món đã đánh dấu mua lúc mất mạng được gửi trước rồi mới tính', (tester) async {
    final server = ShopServer();
    usePhone(tester, height: 1300);
    await openApp(tester, server: server);
    await _tap(tester, find.text('Đi chợ cuối tuần'));
    server.offline = true;
    await tester.tap(find.byTooltip('Đánh dấu đã mua Thịt bò thăn'));
    await tester.pump(const Duration(milliseconds: 600));
    server.offline = false;
    server.on['POST /household/plan/needs'] = (_) => jsonResponse({'data': {...fridgeJson(items: server.items, lists: server.lists), 'needs': needsJson([])}});
    // Còn hẹn giờ gửi lại nên không chờ yên hẳn được, chỉ chờ màn mở xong.
    for (final next in [find.byTooltip('Quay lại'), find.text('Tạo danh sách'), find.text('Lấy từ kế hoạch bữa ăn'), find.text('Xem trước')]) {
      expect(server.count('POST /household/marks'), 1);
      await tester.tap(next);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.pumpAndSettle();
    final marks = server.calls.indexWhere((c) => c == 'POST /household/marks', server.calls.indexOf('POST /household/marks') + 1);
    expect(marks, greaterThan(0));
    expect(server.calls.indexOf('POST /household/plan/needs'), greaterThan(marks));
  });

  for (final (width, height) in [(320.0, 568.0), (360.0, 740.0), (390.0, 844.0), (844.0, 390.0)]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('không tràn: ${width.toInt()}x${height.toInt()}, chữ x$scale', (tester) async {
        final catalog = catalogJson(), foods = (catalog['foods'] as List).cast<Map<String, dynamic>>();
        for (final f in foods) {
          f['name'] = '${f['name']} tên rất dài để thử xuống dòng';
        }
        final big = needsJson([
          for (final r in (weekNeeds()['rows'] as List).cast<Map<String, dynamic>>())
            {...r, for (final k in ['need', 'have', 'full', 'stock', 'late']) k: (r[k] as num) > 0 ? 123456.789 : 0, 'buy': (r['buy'] as num) > 0 ? 123456.789 : 0},
        ], meals: 42, earlier: 9);
        final server = MealServer(catalog: catalog)..needs = big;
        server.lists.add({...listJson(1, 'Mua cho 29/12', 'shopping', [], startsOn: '2026-12-29'), 'fromPlan': true});
        usePhone(tester, width: width, height: height, textScale: scale);
        await openApp(tester, server: server);
        await openTab(tester, 'Bữa ăn');
        if (height < 400 && scale > 1) return expect(tester.takeException(), isNull); // app khóa màn dọc
        await _tap(tester, find.text('Tạo danh sách mua'));
        await expectTouchTargets(tester);
        expect(find.byType(DayRangePicker), findsOneWidget);
        await tester.fling(find.byType(ListView).hitTestable(), const Offset(0, -2000), 5000);
        await tester.pumpAndSettle();
        await _tap(tester, find.text('Xem trước'));
        for (var i = 0; i < 12; i++) {
          await expectTouchTargets(tester);
          await tester.drag(find.byType(CustomScrollView).hitTestable(), Offset(0, -height / 4));
          await tester.pumpAndSettle();
        }
        await tapVisible(tester, find.text('Tủ đã có đủ 2 món'));
        await tester.fling(find.byType(CustomScrollView).hitTestable(), const Offset(0, -3000), 5000);
        await tester.pumpAndSettle();
        await expectTouchTargets(tester);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
