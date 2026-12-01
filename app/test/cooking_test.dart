import 'package:di_cho_thong_minh/data/cooking.dart';
import 'package:di_cho_thong_minh/data/dates.dart';
import 'package:di_cho_thong_minh/data/fridge.dart';
import 'package:di_cho_thong_minh/data/meals.dart';
import 'package:di_cho_thong_minh/ui/buttons.dart';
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

/// Mở bữa thịt bò xào của tối mai (cho 6 người) rồi bấm Đã nấu món này.
Future<void> _openCook(WidgetTester tester, MealServer server) async {
  usePhone(tester, height: 1100);
  await openApp(tester, server: server);
  await openTab(tester, 'Bữa ăn');
  await _tap(tester, find.text('Thịt bò xào hành tây'));
  await _tap(tester, find.text('Đã nấu món này'));
}

String? _trailing(WidgetTester t, String title) =>
    t.widgetList<Text>(find.descendant(of: find.ancestor(of: find.text(title), matching: find.byType(ListRow)).hitTestable().first, matching: find.byType(Text))).last.data;

void main() {
  setUpAll(loadFonts);

  test('gợi ý trừ: theo số người, không quá số tủ có, bỏ đồ quá hạn, khác đơn vị thì để người dùng ghi', () {
    final f = Fridge.fromJson(fridgeJson(items: [itemJson(1, 1, 300, 1, left: 2), itemJson(2, 1, 0.2, 2, left: 9), itemJson(3, 9, 450, 1), itemJson(4, 7, 200, 1), itemJson(5, 2, 900, 1, left: -1)]));
    final r = Recipe.fromJson(recipeJson(1, 'Thử', [(1, 400, 1), (9, 2, 6), (7, 4, 5), (2, 100, 1)]));
    final (:lines, :missing) = cookLines(r, 6, f, _today);
    expect([for (final l in lines) (l.food.name, l.need, l.stock, l.unit.name, l.take)], [('Thịt bò thăn', 600, 500, 'g', 500), ('Hành tây', 3, 3, 'củ', 3), ('Trứng gà', 6, 200, 'g', 0)]);
    expect([for (final m in missing) m.name], ['Thịt ba chỉ']);
  });

  testWidgets('FR-14: xem lại, sửa một món, bỏ một món, cất phần thừa, rồi hoàn tác được', (tester) async {
    final server = MealServer(items: fullFridge());
    await _openCook(tester, server);
    expect(find.text('Cần 750 g, tủ còn 200 g'), findsOneWidget);
    expect([_trailing(tester, 'Thịt bò thăn'), _trailing(tester, 'Hành tây')], ['−200 g', '−3 củ']);
    await expectTouchTargets(tester);

    await _tap(tester, find.text('Thịt bò thăn'));
    await tester.enterText(find.byType(TextField), '250');
    await _tap(tester, find.text('Xong'));
    expect(find.text('Tủ chỉ còn 200 g'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '150');
    await _tap(tester, find.text('Xong'));
    await _tap(tester, find.text('Hành tây'));
    await _tap(tester, find.text('Không trừ món này'));
    expect([_trailing(tester, 'Thịt bò thăn'), _trailing(tester, 'Hành tây')], ['−150 g', 'Không trừ']);

    await _tap(tester, find.byTooltip('Thêm một phần'));
    await _tap(tester, find.byTooltip('Thêm một phần'));
    await _tap(tester, find.text('Ngăn đá'));
    await _tap(tester, find.text('Trừ 1 món khỏi tủ'));
    final sent = server.sent.single;
    expect(sent.remove('requestId'), hasLength(24));
    expect(sent, {
      'call': 'POST /household/cook', 'mealId': 3, 'recipeId': 2, 'servings': 6, //
      'items': [{'foodId': 1, 'quantity': 150, 'unitId': 1}],
      'leftover': {'servings': 2, 'location': 'freezer', 'expiresOn': '2027-02-25', 'estimated': true},
    });
    expect(find.text('Thịt bò xào hành tây: đã trừ 1 món, cất 2 phần'), findsOneWidget);
    await _tap(tester, find.text('Hoàn tác'));
    expect(server.sent.last['call'], 'POST /household/cook/900/undo');
  });

  testWidgets('đổi số người thì tính lại; tủ vừa vơi thì báo và ở lại màn này; tủ trống vẫn ghi đã nấu được', (tester) async {
    final server = MealServer(items: [itemJson(3, 1, 900, 1, left: 2)]);
    await _openCook(tester, server);
    await _tap(tester, find.byTooltip('Bớt một người'));
    expect(_trailing(tester, 'Thịt bò thăn'), '−625 g');
    expect(find.text('Tủ không ghi: Hành tây.'), findsOneWidget);
    server.on['POST /household/cook'] = (_) {
      server.items.clear();
      return errorResponse(409, 'stock_changed', 'Thịt bò thăn trong tủ vừa thay đổi');
    };
    await _tap(tester, find.text('Trừ 1 món khỏi tủ'));
    expect(find.text('Thịt bò thăn trong tủ vừa thay đổi'), findsOneWidget);
    expect(find.text('Ghi là đã nấu'), findsOneWidget);
    server.on.remove('POST /household/cook');
    await _tap(tester, find.text('Ghi là đã nấu'));
    expect(find.text('Thịt bò xào hành tây: đã nấu'), findsOneWidget);
  });

  testWidgets('mất mạng rồi gửi lại thì cùng một mã, tủ không bị trừ hai lần', (tester) async {
    final keys = <Object?>[];
    final server = MealServer(items: fullFridge());
    server.on['POST /household/cook'] = (body) {
      keys.add(body['requestId']);
      return errorResponse(503, 'busy', 'Máy chủ đang bận');
    };
    await _openCook(tester, server);
    await _tap(tester, find.text('Trừ 2 món khỏi tủ'));
    await _tap(tester, find.text('Trừ 2 món khỏi tủ'));
    await _tap(tester, find.byTooltip('Bớt một người'));
    await _tap(tester, find.text('Trừ 2 món khỏi tủ'));
    expect(keys[0], keys[1]);
    expect(keys[2], isNot(keys[1]));
  });

  testWidgets('nấu từ công thức mà hôm nay có xếp món đó thì tính là nấu bữa hôm nay; bữa đã nấu chỉ còn xem', (tester) async {
    usePhone(tester, height: 1100);
    final server = MealServer(meals: [...weekMeals(), {...mealJson(9, '2026-12-29', 'lunch', 4), 'cooked': true}]);
    await openApp(tester, server: server);
    await openTab(tester, 'Bữa ăn');
    expect(find.text('Trưa · 4 người · đã nấu'), findsOneWidget);
    await _tap(tester, find.text('Ba chỉ rang'));
    expect(find.text('Đã nấu món này'), findsNothing);
    expect(find.text('Bỏ khỏi kế hoạch'), findsNothing);
    await _tap(tester, find.text('Xem công thức'));
    await _tap(tester, find.byTooltip('Quay lại'));
    await _tap(tester, find.text('Công thức'));
    await _tap(tester, find.text('Canh chua cá lóc'));
    await _tap(tester, find.widgetWithText(SecondaryButton, 'Đã nấu'));
    await _tap(tester, find.text('Ghi là đã nấu'));
    expect(server.sent.last['mealId'], 1);
  });

  testWidgets('FR-25: món đã nấu nằm riêng trong tủ, tìm và lọc được, ăn bớt một phần rồi hoàn tác', (tester) async {
    usePhone(tester, height: 1100);
    final server = MealServer(items: [itemJson(4, 7, 6, 5, left: 4)], leftovers: [leftoverJson(5, 'Canh chua', 3, left: 0), leftoverJson(6, 'Sườn rim', 1, location: 'freezer', left: 40)]);
    await openApp(tester, server: server);
    await openTab(tester, 'Tủ lạnh');
    expect(find.text('Món đã nấu (2)'), findsOneWidget);
    await _tap(tester, find.text('Ngăn đá').first);
    expect(find.text('Món đã nấu (1)'), findsOneWidget);
    await _tap(tester, find.text('Tất cả'));
    await tester.enterText(find.byType(TextField), 'canh');
    await tester.pumpAndSettle();
    expect([find.text('Canh chua').evaluate().length, find.text('Sườn rim').evaluate().length, find.text('Trứng gà').evaluate().length], [1, 0, 0]);
    await _tap(tester, find.text('Canh chua'));
    expect(find.text('Không ghi hạn'), findsNothing);
    expect(find.text('Kệ bếp'), findsNothing);
    await _tap(tester, find.text('Lấy ra khỏi tủ'));
    await expectTouchTargets(tester);
    await _tap(tester, find.byTooltip('Bớt một phần').last);
    await _tap(tester, find.text('Đã ăn'));
    expect(server.sent.last, {'call': 'POST /household/leftovers/5/out', 'reason': 'used', 'version': 1, 'servings': 2});
    expect(find.text('Canh chua: đã ăn 2 phần'), findsOneWidget);
    await _tap(tester, find.text('Hoàn tác'));
    expect(server.sent.last['call'], 'POST /household/leftovers/undo/901');
    await _tap(tester, find.text('Canh chua'));
    await _tap(tester, find.text('Ngăn đá'));
    await _tap(tester, find.text('Lưu'));
    expect(server.sent.last, {'call': 'PUT /household/leftovers/5', 'version': 1, 'servings': 3, 'location': 'freezer', 'expiresOn': '2027-02-25', 'estimated': true});
  });

  testWidgets('lấy ra một phần; ghi nhiều hơn số đang có thì báo', (tester) async {
    usePhone(tester, height: 1100);
    final sent = <Map<String, dynamic>>[];
    await openFridge(tester, fridgeServer(sent: sent));
    await _tap(tester, find.text('Trứng gà'));
    await _tap(tester, find.text('Lấy ra khỏi tủ'));
    final amount = find.descendant(of: find.byType(AmountField), matching: find.byType(TextField)).last;
    await tester.enterText(amount, '7');
    await _tap(tester, find.text('Đã dùng'));
    expect(find.text('Tủ chỉ còn 6 quả'), findsOneWidget);
    await tester.enterText(amount, '2');
    await _tap(tester, find.text('Đã dùng'));
    expect(sent.single['quantity'], 2);
    expect(find.text('Trứng gà: đã dùng 2 quả'), findsOneWidget);
  });

  testWidgets('FR-24: kiểm tra cả tủ một lượt, chỉ gửi món đã chạm; hoàn tác đưa về hết', (tester) async {
    usePhone(tester, height: 1500);
    final sent = <Map<String, dynamic>>[];
    await openFridge(tester, fridgeServer(sent: sent));
    await _tap(tester, find.byTooltip('Kiểm tra tủ'));
    await expectTouchTargets(tester);
    Finder pill(String food, String label) => find.descendant(of: find.ancestor(of: find.text(food), matching: find.byType(ListRow)), matching: find.text(label));
    await _tap(tester, pill('Trứng gà', 'Đã hết'));
    await _tap(tester, pill('Thịt ba chỉ', 'Bỏ đi'));
    await _tap(tester, pill('Cá lóc', 'Đã hết'));
    await _tap(tester, pill('Cá lóc', 'Còn'));
    await _tap(tester, find.text('Lấy 2 món ra'));
    expect([for (final s in sent) (s['call'], s['reason'])], [('POST /household/fridge/4/out', 'used'), ('POST /household/fridge/5/out', 'discarded')]);
    await _tap(tester, find.text('Hoàn tác'));
    expect(sent, hasLength(4));
    expect(find.text('Đã đưa các món trở lại tủ'), findsOneWidget);
  });

  for (final (width, height, scale) in [(320.0, 568.0, 1.0), (320.0, 568.0, 2.0), (390.0, 844.0, 1.3), (600.0, 960.0, 1.0)]) {
    testWidgets('không tràn: ${width.toInt()}x${height.toInt()}, chữ x$scale', (tester) async {
      usePhone(tester, width: width, height: height, textScale: scale);
      final server = MealServer(items: fullFridge(), leftovers: [leftoverJson(5, 'Canh chua cá lóc nấu dứa cà chua', 12)], meals: [mealJson(1, '2026-12-27', 'dinner', 2, servings: 12)]);
      await openApp(tester, server: server);
      await openTab(tester, 'Tủ lạnh');
      await tapVisible(tester, find.textContaining('Canh chua'));
      await tapVisible(tester, find.text('Lấy ra khỏi tủ'));
      await expectTouchTargets(tester);
      await _tap(tester, find.byTooltip('Đóng'));
      await _tap(tester, find.byTooltip('Quay lại'));
      await tapVisible(tester, find.byTooltip('Kiểm tra tủ'));
      await expectTouchTargets(tester);
      await _tap(tester, find.byTooltip('Quay lại'));
      await openTab(tester, 'Bữa ăn');
      await tapVisible(tester, find.text('Thịt bò xào hành tây'));
      await tapVisible(tester, find.text('Đã nấu món này'));
      await expectTouchTargets(tester);
      await tapVisible(tester, find.byTooltip('Thêm một phần'));
      await expectTouchTargets(tester);
    });
  }
}
