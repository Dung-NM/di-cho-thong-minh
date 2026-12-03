import 'package:di_cho_thong_minh/data/catalog.dart';
import 'package:di_cho_thong_minh/data/dates.dart';
import 'package:di_cho_thong_minh/data/fridge.dart';
import 'package:di_cho_thong_minh/data/meals.dart';
import 'package:di_cho_thong_minh/data/suggest.dart';
import 'package:di_cho_thong_minh/ui/inputs.dart';
import 'package:di_cho_thong_minh/ui/panels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'meal_server.dart';
import 'support.dart';

final _today = dayOf(kToday);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

List<String> _rows(WidgetTester t) => [for (final r in t.widgetList<ListRow>(find.byType(ListRow).hitTestable())) r.title];

Future<void> _open(WidgetTester tester, MealServer server, {bool recipes = false, double height = 1200}) async {
  usePhone(tester, height: height);
  await openApp(tester, server: server);
  await openTab(tester, 'Bữa ăn');
  if (recipes) await _tap(tester, find.text('Công thức'));
}

void main() {
  setUpAll(loadFonts);

  test('đồ thiếu làm tròn lên theo cách đi mua, đổi về đơn vị hay dùng', () {
    final f = Fridge.fromJson(fridgeJson(items: [itemJson(1, 1, 200, 1, left: 2), itemJson(2, 4, 900, 1, left: 3), itemJson(3, 9, 150, 1), itemJson(4, 2, 900, 1, left: -1)]));
    final r = Recipe.fromJson(recipeJson(1, 'Thử', [(1, 500, 1), (4, 1.2005, 2), (9, 2, 6), (7, 1, 5), (2, 100, 1), (10, 1, 2)]));
    final lines = shortages(r, 5, f, _today);
    String name(int id) => f.catalog.unitOf(id).name;
    expect([for (final l in lines) (f.catalog.foodOf(l.foodId).name, l.quantity, name(l.unitId))], [
      ('Thịt bò thăn', 425, 'g'), ('Thịt gà ta', 0.6, 'kg'), ('Hành tây', 2, 'củ'), ('Trứng gà', 2, 'quả'), ('Thịt ba chỉ', 125, 'g'), ('Cà chua', 1250, 'g'), //
    ]);
    expect(shortages(r, 1, Fridge.fromJson(fridgeJson(items: [itemJson(1, 1, 125, 1), itemJson(2, 4, 1, 2), itemJson(3, 9, 5, 6), itemJson(5, 7, 1, 5), itemJson(6, 2, 900, 1), itemJson(7, 10, 1, 2)])), _today), isEmpty);
  });

  test('câu giải thích gợi ý', () {
    final c = Catalog.fromJson(catalogJson());
    String why(Map<String, dynamic> j) => Suggestion.fromJson(j).why(c);
    expect(why(suggestJson(1)), 'Đủ đồ');
    expect(why(suggestJson(1, spices: [9], expiring: [1])), 'Đủ đồ, xem lại hành tây · dùng thịt bò thăn sắp hết hạn');
    expect(why(suggestJson(1, missing: [1, 2, 6, 7])), 'Mua thêm thịt bò thăn, thịt ba chỉ và 2 món nữa');
  });

  testWidgets('Hợp với tủ: theo thứ tự máy chủ xếp, nói rõ thiếu gì; tìm món theo nguyên liệu', (tester) async {
    final server = MealServer(library: someLibrary(), suggestions: [suggestJson(503), suggestJson(2, missing: [9], expiring: [1])]);
    await _open(tester, server, recipes: true);
    await tester.enterText(find.byType(TextField), 'trứng, ca chua');
    await tester.pumpAndSettle();
    expect(_rows(tester), ['Canh trứng cà chua', 'Trứng chiên cà chua']);
    await tester.enterText(find.byType(TextField), '');
    await _tap(tester, find.text('Hợp với tủ'));
    expect(_rows(tester), ['Canh trứng cà chua', 'Thịt bò xào hành tây']);
    expect(find.text('Mua thêm hành tây · dùng thịt bò thăn sắp hết hạn'), findsOneWidget);
    await expectTouchTargets(tester);
  });

  testWidgets('tủ trống thì nói vì sao không có gợi ý', (tester) async {
    await _open(tester, MealServer(), recipes: true);
    await _tap(tester, find.text('Hợp với tủ'));
    expect(find.textContaining('Tủ chưa có đồ cho công thức nào'), findsOneWidget);
  });

  testWidgets('công thức cho biết nhà còn và thiếu theo số người, thêm đồ thiếu vào danh sách đang có', (tester) async {
    final server = MealServer(items: fullFridge())..lists.add({'id': 7, 'name': 'Đi chợ', 'startsOn': '2026-12-27', 'endsOn': '2026-12-27', 'status': 'shopping', 'fromPlan': false, 'items': <Object>[]});
    await _open(tester, server, recipes: true);
    await _tap(tester, find.text('Thịt bò xào hành tây'));
    expect(find.text('Nhà còn 200 g, thiếu 300 g'), findsOneWidget);
    expect(find.text('Nhà còn 3 củ'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await _tap(tester, find.byTooltip('Thêm một người'));
    }
    expect(find.text('Nhà còn 3 củ, thiếu 1 củ'), findsOneWidget);
    await _tap(tester, find.text('Thêm 2 món thiếu vào danh sách mua'));
    await _tap(tester, find.text('Đi chợ').last);
    final sent = server.sent.single..remove('requestId');
    expect(sent, {'call': 'POST /household/lists/7/items', 'items': [{'foodId': 1, 'quantity': 800, 'unitId': 1}, {'foodId': 9, 'quantity': 1, 'unitId': 6}]});
    expect(find.text('Đã thêm 2 món vào Đi chợ'), findsOneWidget);
  });

  testWidgets('chưa có danh sách thì tạo mới; mất mạng giữa chừng rồi bấm lại không tạo hai danh sách', (tester) async {
    final server = MealServer();
    await _open(tester, server, recipes: true);
    await _tap(tester, find.text('Ba chỉ rang'));
    await _tap(tester, find.text('Thêm 1 món thiếu vào danh sách mua'));
    server.on['POST /household/lists/700/items'] = (_) => errorResponse(503, 'busy', 'Máy chủ đang bận');
    await _tap(tester, find.text('Danh sách mới'));
    expect(find.text('Máy chủ đang bận'), findsOneWidget);
    server.on.clear();
    server.on['GET /household/data'] = (_) => jsonResponse({'data': fridgeJson()});
    await _tap(tester, find.text('Danh sách mới'));
    final created = [for (final s in server.sent) if (s['call'] == 'POST /household/lists') s];
    expect(created.map((s) => s['requestId']).toSet(), hasLength(1));
    expect(created.first['name'], 'Mua nấu ba chỉ rang');
  });

  testWidgets('thực đơn: chọn ngày và bữa, bỏ một món, đổi một món, rồi xếp vào kế hoạch', (tester) async {
    final server = MealServer(library: someLibrary())..menu = [dishJson('2026-12-28', 'dinner', 2, [1, 503]), dishJson('2026-12-28', 'dinner', 503), dishJson('2026-12-29', 'lunch', 502, [2])];
    await _open(tester, server);
    await _tap(tester, find.text('Gợi ý thực đơn'));
    await _tap(tester, find.bySemanticsLabel(RegExp('28')).hitTestable().first);
    await _tap(tester, find.byTooltip('Bớt một ngày'));
    await _tap(tester, find.text('Trưa'));
    await _tap(tester, find.text('1 món'));
    await expectTouchTargets(tester);
    await _tap(tester, find.text('Xem gợi ý'));
    expect(server.sent.last, {'call': 'POST /household/menu', 'startsOn': '2026-12-28', 'days': 2, 'meals': ['dinner', 'lunch'], 'dishes': 1, 'servings': 4});
    await expectTouchTargets(tester);
    expect(find.byTooltip('Đổi món khác thay Canh trứng cà chua'), findsNothing); // không còn món nào khác
    await _tap(tester, find.byTooltip('Đổi món khác thay Thịt bò xào hành tây'));
    expect(find.text('Canh chua cá lóc'), findsOneWidget);
    await _tap(tester, find.text('Gà kho gừng'));
    await _tap(tester, find.text('Xếp 2 món vào kế hoạch'));
    final sent = server.sent.last..remove('requestId');
    expect(sent, {
      'call': 'POST /household/menu/save', 'servings': 4, //
      'items': [{'date': '2026-12-28', 'meal': 'dinner', 'recipeId': 1}, {'date': '2026-12-28', 'meal': 'dinner', 'recipeId': 503}],
    });
    expect(find.text('Đã xếp 2 món vào kế hoạch'), findsOneWidget);
  });

  testWidgets('các bữa đã có món hết thì nói rõ, không mở trang trống', (tester) async {
    await _open(tester, MealServer()..menu = null);
    await _tap(tester, find.text('Gợi ý thực đơn'));
    await _tap(tester, find.text('Xem gợi ý'));
    expect(find.textContaining('đã có món cả rồi'), findsOneWidget);
    expect(find.text('Thực đơn gợi ý'), findsNothing);
  });

  for (final (width, height, scale) in [(320.0, 568.0, 1.0), (320.0, 568.0, 2.0), (390.0, 844.0, 1.3), (600.0, 960.0, 1.0)]) {
    testWidgets('không tràn: ${width.toInt()}x${height.toInt()}, chữ x$scale', (tester) async {
      usePhone(tester, width: width, height: height, textScale: scale);
      final server = MealServer(items: fullFridge(), library: someLibrary(), suggestions: [suggestJson(2, missing: [1, 2, 6, 7], expiring: [1, 2, 4])])..menu = [dishJson('2026-12-28', 'dinner', 2, [1]), dishJson('2026-12-28', 'dinner', 503)];
      await openApp(tester, server: server);
      await openTab(tester, 'Bữa ăn');
      await tapVisible(tester, find.text('Gợi ý thực đơn'));
      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await tester.pumpAndSettle();
      await expectTouchTargets(tester);
      await _tap(tester, find.text('Xem gợi ý'));
      await expectTouchTargets(tester);
      await _tap(tester, find.byTooltip('Quay lại'));
      await _tap(tester, find.byTooltip('Quay lại'));
      await _tap(tester, find.text('Công thức'));
      await tapVisible(tester, find.widgetWithText(ChoicePill, 'Hợp với tủ'));
      await tapVisible(tester, find.text('Thịt bò xào hành tây'));
      await expectTouchTargets(tester);
      await tapVisible(tester, find.textContaining('món thiếu'));
      await expectTouchTargets(tester);
    });
  }
}
