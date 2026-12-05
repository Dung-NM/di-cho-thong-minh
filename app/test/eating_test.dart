import 'package:di_cho_thong_minh/data/catalog.dart';
import 'package:di_cho_thong_minh/data/eating.dart';
import 'package:di_cho_thong_minh/data/meals.dart';
import 'package:di_cho_thong_minh/data/nutrition.dart';
import 'package:di_cho_thong_minh/ui/panels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'meal_server.dart';
import 'support.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Minh dị ứng trứng; món 503 và 3 có trứng.
Eating _home({bool ai = true}) => (
  eaters: [eaterJson(1, 'Lan'), eaterJson(2, 'Minh', allergies: ['egg', 'fish'], avoid: [9], taste: 'thích cay')],
  conflicts: [conflictJson(503, 2, 'allergy', 'egg'), conflictJson(3, 2, 'allergy', 'egg'), conflictJson(2, 2, 'avoid', 9)],
  ai: ai,
);

MealServer _server({bool ai = true}) => MealServer(items: fullFridge(), library: someLibrary())
  ..eating = _home(ai: ai)
  ..ideas = {'by': 'ai', 'reason': null, 'ideas': [newDishJson(), ideaJson(4, 'Nhanh gọn.')]};

Future<void> _openIdeas(WidgetTester tester, MealServer server) async {
  usePhone(tester, height: 1200);
  await openApp(tester, server: server);
  await openTab(tester, 'Bữa ăn');
  await _tap(tester, find.text('Hôm nay nấu gì'));
}

void main() {
  setUpAll(loadFonts);

  test('câu tóm tắt cách ăn uống và câu cảnh báo', () {
    final c = Catalog.fromJson(catalogJson());
    Eater e(Map<String, dynamic> j) => Eater.fromJson(j);
    expect(e(eaterJson(1, 'Lan')).summary(c), isNull);
    expect(e(eaterJson(1, 'Lan', allergies: ['egg', 'milk'], diet: 'vegan', avoid: [1, 2, 9, 10], taste: 'Ăn nhạt')).summary(c), 'Dị ứng trứng, sữa · Chay không trứng sữa · Không ăn thịt bò thăn, thịt ba chỉ, hành tây và 1 món nữa · Ăn nhạt');
    final eaters = [for (final j in _home().eaters) e(j)];
    String? warn(List<Map<String, dynamic>> list) => clashText([for (final j in list) Clash.fromJson(j)], eaters, c);
    expect(warn([]), isNull);
    expect(warn([conflictJson(5, 2, 'allergy', 'egg'), conflictJson(5, 1, 'diet', 'vegetarian'), conflictJson(5, 2, 'avoid', 9)]), 'Lan ăn chay. Minh dị ứng trứng, không ăn hành tây.');
  });

  test('dinh dưỡng mỗi người: đổi về gam, món chưa có số liệu thì nói rõ', () {
    final c = Catalog.fromJson(catalogJson());
    Portions? of(List<(int, num, int)> lines, [int servings = 4]) => nutritionOf(Recipe.fromJson(recipeJson(1, 'Thử', lines, servings: servings)), c);
    final beef = of([(1, 0.5, 2), (9, 2, 6), (7, 4, 5), (4, 1, 2)])!;
    // (500 g bò × 131 + 300 g hành × 40 + 200 g trứng × 143) / 100 / 4 người
    expect(beef.kcal, closeTo((655 + 120 + 286) / 4, 0.01));
    expect(beef.unknown.single.name, 'Thịt gà ta');
    expect(nutritionText(beef), 'Khoảng 270 kcal · 35 g đạm · 10 g béo · 7 g đường bột');
    expect(of([(4, 1, 2)]), isNull);
    expect(of([(7, 2, 6), (1, 100, 1)], 1)!.unknown.single.name, 'Trứng gà'); // không biết một "củ" trứng nặng bao nhiêu
  });

  testWidgets('ghi cách ăn uống của tôi, cả nhà thấy ở tab Gia đình', (tester) async {
    usePhone(tester, height: 1400);
    final server = _server();
    await openApp(tester, server: server);
    await openTab(tester, 'Gia đình');
    expect(find.text('Dị ứng trứng, cá, nước mắm · Không ăn hành tây · thích cay'), findsOneWidget);
    await _tap(tester, find.text('Ăn uống của tôi'));
    await _tap(tester, find.text('Tôm, cua, mực'));
    expect(find.textContaining('có thể sót'), findsOneWidget);
    await _tap(tester, find.text('Ăn chay'));
    await _tap(tester, find.text('Chọn món không ăn'));
    await tester.enterText(find.byType(TextField).last, 'ca chua');
    await tester.pumpAndSettle();
    await _tap(tester, find.byType(ListRow).hitTestable().first);
    await expectTouchTargets(tester);
    await _tap(tester, find.text('Chọn 1 món'));
    await tester.enterText(find.byType(TextField).last, 'Ít dầu mỡ ');
    await expectTouchTargets(tester);
    await _tap(tester, find.text('Lưu'));
    expect(server.sent.single, {'call': 'PUT /household/eating', 'allergies': ['shellfish'], 'diet': 'vegetarian', 'avoid': [10], 'taste': 'Ít dầu mỡ'});
    expect(find.text('Đã lưu cách ăn uống của bạn'), findsOneWidget);
    expect(find.text('Dị ứng tôm, cua, mực · Ăn chay · Không ăn cà chua · Ít dầu mỡ'), findsOneWidget);
  });

  testWidgets('món có người không ăn được thì cảnh báo trong công thức và trong danh sách', (tester) async {
    usePhone(tester, height: 1200);
    await openApp(tester, server: _server());
    await openTab(tester, 'Bữa ăn');
    await _tap(tester, find.text('Công thức'));
    expect(find.byIcon(Icons.favorite), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Có người dị ứng')), findsNWidgets(2));
    await _tap(tester, find.text('Thịt bò xào hành tây'));
    expect(find.text('Minh không ăn hành tây.'), findsOneWidget);
  });

  testWidgets('hỏi AI: gửi điều muốn ăn và người ăn, đọc món mới, lưu thành công thức của nhà', (tester) async {
    final server = _server();
    await _openIdeas(tester, server);
    expect(find.textContaining('Không gửi tên hay email'), findsOneWidget);
    await tester.enterText(find.byType(TextField), ' món chua nhẹ ');
    await _tap(tester, find.widgetWithText(InkWell, 'Minh').last);
    await expectTouchTargets(tester);
    await _tap(tester, find.text('Gợi ý món'));
    expect(server.sent.single, {'call': 'POST /household/ideas', 'wish': 'món chua nhẹ', 'servings': 4, 'eaters': [1]});
    expect(find.text('Món mới'), findsOneWidget);
    expect(find.text('Mua thêm cà chua'), findsOneWidget);
    await expectTouchTargets(tester);
    await _tap(tester, find.text('Bò hầm cà chua'));
    expect(find.textContaining('do AI soạn'), findsOneWidget);
    expect(server.recipes.any((r) => r['name'] == 'Bò hầm cà chua'), isFalse); // đọc thôi thì chưa lưu gì
    await _tap(tester, find.text('Lưu vào công thức của nhà'));
    expect(server.recipes.last['name'], 'Bò hầm cà chua');
    expect(find.text('Đã lưu công thức'), findsOneWidget);
    await _tap(tester, find.text('Thêm vào kế hoạch'));
    await _tap(tester, find.text('Thêm vào kế hoạch').last);
    expect(server.meals.last['recipeId'], server.recipes.last['id']);
    expect(find.text('Kế hoạch'), findsOneWidget); // về lại tab Bữa ăn
  });

  testWidgets('AI chưa bật thì nói rõ và vẫn gợi ý; AI lỗi thì báo; không có món nào thì ở lại trang', (tester) async {
    final server = _server(ai: false)..ideas = {'by': 'rules', 'reason': 'off', 'ideas': [ideaJson(2)]};
    await _openIdeas(tester, server);
    expect(find.textContaining('AI chưa bật'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await _tap(tester, find.text('Gợi ý món'));
    expect(find.text('Thịt bò xào hành tây'), findsOneWidget);
    expect(find.byType(NoteBox).hitTestable(), findsNothing);
    await _tap(tester, find.byTooltip('Quay lại'));
    server.ideas = {'by': 'rules', 'reason': 'failed', 'ideas': [ideaJson(2)]};
    await _tap(tester, find.text('Gợi ý món'));
    expect(find.textContaining('AI chưa trả lời được'), findsOneWidget);
    await _tap(tester, find.byTooltip('Quay lại'));
    server.ideas = {'by': 'rules', 'reason': 'off', 'ideas': <Object>[]};
    await _tap(tester, find.text('Gợi ý món'));
    expect(find.textContaining('Chưa có món nào hợp'), findsOneWidget);
  });

  testWidgets('thực đơn gửi kèm người ăn; nhà chưa ai ghi gì thì không hỏi', (tester) async {
    final server = _server()..menu = [dishJson('2026-12-28', 'dinner', 2)];
    usePhone(tester, height: 1200);
    await openApp(tester, server: server);
    await openTab(tester, 'Bữa ăn');
    await _tap(tester, find.text('Gợi ý thực đơn'));
    await _tap(tester, find.widgetWithText(InkWell, 'Lan').last);
    await _tap(tester, find.widgetWithText(InkWell, 'Minh').last); // người cuối cùng thì không bỏ được
    await _tap(tester, find.text('Xem gợi ý'));
    expect(server.sent.single['eaters'], [2]);
    await _tap(tester, find.byTooltip('Quay lại'));
    await _tap(tester, find.byTooltip('Quay lại'));
    server.eating = (eaters: const [], conflicts: const [], ai: true);
    await tester.drag(find.byType(ListView).hitTestable().last, const Offset(0, 400));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Hôm nay nấu gì'));
    expect(find.text('Ai ăn'), findsNothing);
  });

  for (final (width, height, scale) in [(320.0, 568.0, 1.0), (320.0, 568.0, 2.0), (390.0, 844.0, 1.3), (600.0, 960.0, 1.0)]) {
    testWidgets('không tràn: ${width.toInt()}x${height.toInt()}, chữ x$scale', (tester) async {
      usePhone(tester, width: width, height: height, textScale: scale);
      await openApp(tester, server: _server());
      await openTab(tester, 'Gia đình');
      await tapVisible(tester, find.text('Ăn uống của tôi'));
      await tapVisible(tester, find.text('Tôm, cua, mực'));
      await tapVisible(tester, find.text('Chọn món không ăn'));
      await tester.tap(find.byType(ListRow).hitTestable().first);
      await tester.pumpAndSettle();
      await expectTouchTargets(tester);
      await _tap(tester, find.text('Chọn 1 món'));
      await expectTouchTargets(tester);
      await _tap(tester, find.byTooltip('Quay lại'));
      await openTab(tester, 'Bữa ăn');
      await tapVisible(tester, find.text('Hôm nay nấu gì'));
      await expectTouchTargets(tester);
      await _tap(tester, find.text('Gợi ý món'));
      await expectTouchTargets(tester);
      await tapVisible(tester, find.text('Bò hầm cà chua'));
      await tester.drag(find.byType(ListView).hitTestable().last, const Offset(0, -900));
      await tester.pumpAndSettle();
      await expectTouchTargets(tester);
    });
  }
}
