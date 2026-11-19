import 'dart:async';
import 'dart:convert';

import 'package:di_cho_thong_minh/data/dates.dart';
import 'package:di_cho_thong_minh/data/fridge.dart';
import 'package:di_cho_thong_minh/data/local_store.dart';
import 'package:di_cho_thong_minh/data/meals.dart';
import 'package:di_cho_thong_minh/data/request_id.dart';
import 'package:di_cho_thong_minh/ui/buttons.dart';
import 'package:di_cho_thong_minh/ui/inputs.dart';
import 'package:di_cho_thong_minh/ui/panels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'meal_server.dart';
import 'support.dart';

Finder _amount() => find.descendant(of: find.byType(AmountField), matching: find.byType(TextField));
List<String> _rows(WidgetTester t) => [for (final r in t.widgetList<ListRow>(find.byType(ListRow).hitTestable())) r.title];
String? _trailing(WidgetTester t, String title) {
  final row = find.ancestor(of: find.text(title), matching: find.byType(ListRow)).hitTestable().first;
  return t.widgetList<Text>(find.descendant(of: row, matching: find.byType(Text))).last.data;
}

Finder _day(String label) => find.bySemanticsLabel(label).hitTestable();

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openMeals(WidgetTester tester, FakeServer server, {bool recipes = false, LocalStore? local, double height = 1100}) async {
  usePhone(tester, height: height);
  await openApp(tester, server: server, local: local);
  await openTab(tester, 'Bữa ăn');
  if (recipes) await _tap(tester, find.text('Công thức'));
}

void main() {
  setUpAll(loadFonts);

  group('tính toán', () {
    test('lượng theo số người: 500 g cho 4 người thành 750 g cho 6 người; số lẻ được làm gọn', () {
      final f = Fridge.fromJson(fridgeJson());
      final r = Recipe.fromJson(recipeJson(1, 'Bò xào', [(1, 500, 1), (7, 1, 5), (4, 0.005, 2)]));
      String at(int i, int people) => r.amountText(r.ingredients[i], people, f);
      expect([at(0, 4), at(0, 6), at(0, 3), at(0, 7)], ['500 g', '750 g', '375 g', '875 g']);
      expect([at(1, 4), at(1, 1), at(1, 3), at(1, 6)], ['1 quả', '0,25 quả', '0,75 quả', '1,5 quả']);
      expect([tidyAmount(833.333), tidyAmount(33.333), tidyAmount(0.3333), tidyAmount(0.0333), tidyAmount(0.0001)], [833, 33.3, 0.33, 0.033, 0.001]);
      expect(at(2, 1), '0,001 kg');
    });

    test('trang lịch chứa một ngày, kể cả ngày đã qua', () {
      final today = dayOf(kToday);
      expect([for (final n in [0, 6, 7, -1, -7, -8]) pageOf(addDays(today, n), today)], [0, 0, 1, -1, -1, -2]);
      expect(planDays(today, kFirstPage).first, addDays(today, -56));
    });

    test('hình món nhận ra theo tên, có dấu hay không', () {
      expect([for (final n in ['CANH CHUA cá hú', 'Bò xào sả', 'Ba chỉ rang', 'Cải bó xôi']) dishArt(n)], ['r_canhchua', 'r_boxao', null, null]);
    });

    test('mã lần gửi giữ nguyên khi nội dung không đổi', () {
      final k = RequestKey();
      final a = k.of(('x', 1));
      expect(k.of(('x', 1)), a);
      expect(k.of(('x', 2)), isNot(a));
    });
  });

  group('công thức (FR-10)', () {
    testWidgets('danh sách xếp theo tên, tìm không dấu, không có thì thêm ngay với tên đó', (tester) async {
      final server = MealServer();
      await _openMeals(tester, server, recipes: true);
      expect(_rows(tester), ['Ba chỉ rang', 'Canh chua cá lóc', 'Thịt bò xào hành tây', 'Trứng chiên cà chua']);
      expect(find.text('2 người · 2 nguyên liệu'), findsOneWidget);
      await expectTouchTargets(tester);
      await tester.enterText(find.byType(TextField), 'ca');
      await tester.pumpAndSettle();
      expect(_rows(tester), ['Canh chua cá lóc', 'Trứng chiên cà chua']);
      await tester.enterText(find.byType(TextField), 'gà kho gừng');
      await tester.pumpAndSettle();
      expect(find.text('Không có công thức “gà kho gừng”'), findsOneWidget);
      await _tap(tester, find.text('Thêm “Gà kho gừng”'));
      expect(find.text('Công thức mới'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Gà kho gừng'), findsOneWidget);
    });

    testWidgets('thêm công thức đầu tiên từ đầu đến cuối', (tester) async {
      final server = MealServer(recipes: [], meals: []);
      await _openMeals(tester, server, recipes: true);
      expect(find.text('Chưa có công thức nào'), findsOneWidget);
      await _tap(tester, find.text('Thêm công thức'));
      await expectTouchTargets(tester);
      await _tap(tester, find.text('Lưu công thức'));
      expect(find.text('Đặt tên cho món'), findsOneWidget);
      expect(find.text('Thêm ít nhất một nguyên liệu'), findsOneWidget);
      expect(server.sent, isEmpty);

      await tester.enterText(field('Tên món'), 'Thịt bò xào hành tây');
      await _tap(tester, find.text('Thêm nguyên liệu'));
      expect(find.text('500 g'), findsWidgets);
      await _tap(tester, find.byTooltip('Thêm Thịt bò thăn'));
      await _tap(tester, find.byTooltip('Tăng Thịt bò thăn'));
      await tester.enterText(find.byType(TextField), 'hanh tay');
      await tester.pumpAndSettle();
      await _tap(tester, find.byTooltip('Thêm Hành tây'));
      await _tap(tester, find.text('Thêm 2 nguyên liệu'));
      expect(find.text('Thêm ít nhất một nguyên liệu'), findsNothing);
      expect([_trailing(tester, 'Thịt bò thăn'), _trailing(tester, 'Hành tây')], ['550 g', '1 củ']);
      await expectTouchTargets(tester);

      await _tap(tester, find.byTooltip('Bớt một người'));
      await _tap(tester, find.text('Hành tây'));
      await expectTouchTargets(tester);
      await tester.enterText(_amount(), '0');
      await _tap(tester, find.text('Lưu'));
      expect(find.text('Số lượng phải lớn hơn 0'), findsOneWidget);
      await tester.enterText(_amount(), '2');
      await _tap(tester, find.text('Lưu'));
      await tester.enterText(field('Cách nấu'), 'Thái bò\nXào bò');
      await _tap(tester, find.text('Lưu công thức'));
      expect(server.sent.single..remove('requestId'), {
        'call': 'POST /household/recipes', 'name': 'Thịt bò xào hành tây', 'servings': 3, 'steps': 'Thái bò\nXào bò', //
        'ingredients': [{'foodId': 1, 'quantity': 550, 'unitId': 1}, {'foodId': 9, 'quantity': 2, 'unitId': 6}],
      });
      expect(find.text('Đã lưu công thức'), findsOneWidget);
      expect(find.text('3 người'), findsOneWidget);
      expect(find.text('Xào bò'), findsOneWidget);
      await _tap(tester, find.byTooltip('Quay lại'));
      expect(_rows(tester), ['Thịt bò xào hành tây']);
    });

    testWidgets('nguyên liệu đã có thì không chọn lại được; món chưa có thì thêm mới tại chỗ; bỏ một nguyên liệu', (tester) async {
      final server = MealServer();
      await _openMeals(tester, server, recipes: true);
      await _tap(tester, find.text('Ba chỉ rang'));
      await _tap(tester, find.byTooltip('Tùy chọn công thức'));
      await expectTouchTargets(tester);
      await _tap(tester, find.text('Sửa công thức'));
      await _tap(tester, find.text('Thêm nguyên liệu'));
      await tester.enterText(find.byType(TextField), 'thit ba');
      await tester.pumpAndSettle();
      expect(find.text('Đã có trong công thức'), findsOneWidget);
      expect(find.byTooltip('Thêm Thịt ba chỉ'), findsNothing);
      await tester.enterText(find.byType(TextField), 'mắm ruốc');
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Thêm “Mắm ruốc”'));
      await _tap(tester, find.widgetWithText(ChoicePill, 'Gia vị').last);
      await _tap(tester, find.text('Thêm món này'));
      await _tap(tester, find.text('Thêm 1 nguyên liệu'));
      expect(_rows(tester), ['Thịt ba chỉ', 'Mắm ruốc']);
      await _tap(tester, find.text('Thịt ba chỉ'));
      await _tap(tester, find.text('Bỏ khỏi công thức'));
      await _tap(tester, find.text('Lưu công thức'));
      expect([server.sent.last['version'], (server.sent.last['ingredients'] as List).length], [1, 1]);
      expect(_rows(tester), ['Mắm ruốc']);
    });

    testWidgets('xem: đổi số người thì nguyên liệu đổi theo', (tester) async {
      await _openMeals(tester, MealServer(), recipes: true);
      await _tap(tester, find.text('Thịt bò xào hành tây'));
      expect(_trailing(tester, 'Thịt bò thăn'), '500 g');
      await expectTouchTargets(tester);
      await _tap(tester, find.byTooltip('Thêm một người'));
      await _tap(tester, find.byTooltip('Thêm một người'));
      expect([_trailing(tester, 'Thịt bò thăn'), _trailing(tester, 'Hành tây')], ['750 g', '3 củ']);
      for (var i = 0; i < 8; i++) {
        await tester.tap(find.byTooltip('Bớt một người'));
        await tester.pump();
      }
      expect(find.text('1 người'), findsOneWidget);
      expect(_trailing(tester, 'Thịt bò thăn'), '125 g');
    });

    testWidgets('trùng tên thì báo ở ô tên; mất mạng rồi bấm lại không thành hai công thức', (tester) async {
      final server = MealServer();
      await _openMeals(tester, server, recipes: true);
      await _tap(tester, find.text('Thêm công thức'));
      await tester.enterText(field('Tên món'), 'canh chua cá lóc');
      await _tap(tester, find.text('Thêm nguyên liệu'));
      await _tap(tester, find.byTooltip('Thêm Trứng gà'));
      await _tap(tester, find.text('Thêm 1 nguyên liệu'));
      await _tap(tester, find.text('Lưu công thức'));
      expect(find.text('Nhà mình đã có công thức “canh chua cá lóc”'), findsOneWidget);
      await tester.enterText(field('Tên món'), 'Trứng luộc');
      server.dropNext = true;
      await _tap(tester, find.text('Lưu công thức'));
      expect(find.textContaining('Không kết nối được máy chủ'), findsOneWidget);
      await _tap(tester, find.text('Lưu công thức'));
      expect(server.recipes.where((r) => r['name'] == 'Trứng luộc'), hasLength(1));
      expect(find.text('Đã lưu công thức'), findsOneWidget);
    });

    testWidgets('đang ghi mà quay lại thì hỏi; chưa ghi gì thì không hỏi', (tester) async {
      await _openMeals(tester, MealServer(), recipes: true);
      await _tap(tester, find.text('Thêm công thức'));
      await _tap(tester, find.byTooltip('Quay lại'));
      expect(_rows(tester), hasLength(4));
      await _tap(tester, find.text('Thêm công thức'));
      await tester.enterText(field('Cách nấu'), 'Rửa rau');
      await tester.pumpAndSettle();
      await _tap(tester, find.byTooltip('Quay lại'));
      expect(find.text('Bỏ phần vừa ghi?'), findsOneWidget);
      await _tap(tester, find.text('Ghi tiếp'));
      expect(find.text('Rửa rau'), findsOneWidget);
      await _tap(tester, find.byTooltip('Quay lại'));
      await _tap(tester, find.text('Bỏ và quay lại'));
      expect(_rows(tester), hasLength(4));
    });

    testWidgets('bấm Quay lại đúng lúc máy chủ trả lời thì chỉ đóng một màn', (tester) async {
      final server = MealServer();
      await _openMeals(tester, server, recipes: true);
      await _tap(tester, find.text('Ba chỉ rang'));
      await _tap(tester, find.byTooltip('Tùy chọn công thức'));
      await _tap(tester, find.text('Sửa công thức'));
      await tester.enterText(field('Cách nấu'), 'Rang cháy cạnh');
      final reply = server.hold = Completer<void>();
      await tester.tap(find.text('Lưu công thức'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byTooltip('Quay lại'));
      await tester.pump(const Duration(milliseconds: 50));
      reply.complete();
      server.hold = null;
      await tester.pumpAndSettle();
      expect(find.text('Rang cháy cạnh'), findsOneWidget);
      expect(find.byTooltip('Tùy chọn công thức'), findsOneWidget);
    });

    Future<MealServer> editing(WidgetTester tester) async {
      final server = MealServer();
      await _openMeals(tester, server, recipes: true);
      await _tap(tester, find.text('Ba chỉ rang'));
      await _tap(tester, find.byTooltip('Tùy chọn công thức'));
      await _tap(tester, find.text('Sửa công thức'));
      await tester.enterText(field('Cách nấu'), 'Phần của tôi');
      return server;
    }

    testWidgets('người khác vừa sửa: giữ phần tôi ghi rồi lưu lần nữa thì thay bản kia', (tester) async {
      final server = await editing(tester);
      server.recipes[3].addAll({'steps': 'Phần của Minh', 'version': 2});
      await _tap(tester, find.text('Lưu công thức'));
      expect(find.text('Có người vừa sửa công thức này'), findsOneWidget);
      await _tap(tester, find.text('Giữ phần tôi ghi'));
      expect(find.textContaining('thì bản của bạn thay bản đó'), findsOneWidget);
      expect(find.text('Phần của tôi'), findsOneWidget);
      expect(server.recipes[3]['steps'], 'Phần của Minh');
      await _tap(tester, find.text('Lưu công thức'));
      expect(server.recipes[3]['steps'], 'Phần của tôi');
    });

    testWidgets('người khác vừa sửa: xem bản mới', (tester) async {
      final server = await editing(tester);
      server.recipes[3].addAll({'steps': 'Phần của Minh', 'version': 2});
      await _tap(tester, find.text('Lưu công thức'));
      await _tap(tester, find.text('Xem bản mới'));
      expect(find.text('Phần của Minh'), findsOneWidget);
      await _tap(tester, find.byTooltip('Quay lại')); // chưa sửa gì thêm nên không hỏi
      expect(find.text('Bỏ phần vừa ghi?'), findsNothing);
    });

    testWidgets('người khác vừa xóa lúc đang sửa: lưu lần nữa thì thành công thức mới', (tester) async {
      final server = await editing(tester);
      server.recipes.removeAt(3);
      await _tap(tester, find.text('Lưu công thức'));
      expect(find.textContaining('vừa bị xóa ở máy khác'), findsOneWidget);
      await _tap(tester, find.text('Lưu công thức'));
      expect(server.recipes.last, containsPair('steps', 'Phần của tôi'));
      expect(find.text('Ba chỉ rang'), findsOneWidget);
      expect(find.text('Đã lưu công thức'), findsOneWidget);
    });

    testWidgets('BR-08: món bị ẩn vẫn hiện trong công thức cũ; món vừa chọn mà bị ẩn thì chỉ ra', (tester) async {
      final server = MealServer(recipes: [recipeJson(1, 'Sườn ram', [(3, 600, 1)])], meals: []);
      await _openMeals(tester, server, recipes: true);
      await _tap(tester, find.text('Sườn ram'));
      expect(_trailing(tester, 'Sườn non'), '600 g');
      await _tap(tester, find.byTooltip('Quay lại'));
      await _tap(tester, find.text('Thêm công thức'));
      await tester.enterText(field('Tên món'), 'Trứng luộc');
      await _tap(tester, find.text('Thêm nguyên liệu'));
      await _tap(tester, find.byTooltip('Thêm Trứng gà'));
      await _tap(tester, find.text('Thêm 1 nguyên liệu'));
      ((server.catalog['foods'] as List)[6] as Map)['hidden'] = true;
      await _tap(tester, find.text('Lưu công thức'));
      expect(find.textContaining('Có món không còn trong danh mục'), findsOneWidget);
      expect(find.text('Không còn trong danh mục, bạn bỏ món này ra nhé'), findsOneWidget);
    });

    testWidgets('xóa: nêu rõ các ngày đã xếp, xóa rồi hoàn tác thì các bữa trở lại', (tester) async {
      final server = MealServer();
      await _openMeals(tester, server, recipes: true);
      await _tap(tester, find.text('Canh chua cá lóc'));
      await _tap(tester, find.byTooltip('Tùy chọn công thức'));
      await _tap(tester, find.text('Xóa công thức'));
      expect(find.text('Món này đang có trong kế hoạch ngày 27/12, 30/12. Xóa công thức sẽ bỏ món khỏi những ngày đó.'), findsOneWidget);
      await _tap(tester, find.text('Giữ lại'));
      expect(server.sent, isEmpty);
      await _tap(tester, find.byTooltip('Tùy chọn công thức'));
      await _tap(tester, find.text('Xóa công thức'));
      await _tap(tester, find.text('Xóa công thức').last);
      expect(find.text('Đã xóa Canh chua cá lóc'), findsOneWidget);
      expect(_rows(tester), hasLength(3));
      await _tap(tester, find.text('Hoàn tác'));
      expect(find.text('Đã lấy lại Canh chua cá lóc'), findsOneWidget);
      await _tap(tester, find.text('Kế hoạch'));
      expect(find.text('Canh chua cá lóc'), findsNWidgets(2));
    });

    testWidgets('xóa: câu hỏi đúng khi chỉ có một ngày, nhiều ngày, hoặc chỉ có bữa đã qua', (tester) async {
      final server = MealServer(meals: [
        mealJson(1, '2026-12-28', 'lunch', 4), mealJson(2, '2026-12-28', 'dinner', 4), mealJson(3, '2026-12-20', 'dinner', 3), //
        for (var i = 0; i < 7; i++) mealJson(10 + i, '2027-01-0${i + 1}', 'dinner', 1),
      ]);
      await _openMeals(tester, server, recipes: true);
      Future<void> ask(String name, String text) async {
        await _tap(tester, find.text(name));
        await _tap(tester, find.byTooltip('Tùy chọn công thức'));
        await _tap(tester, find.text('Xóa công thức'));
        expect(find.text(text), findsOneWidget);
        await _tap(tester, find.text('Giữ lại'));
        await _tap(tester, find.byTooltip('Quay lại'));
      }

      await ask('Ba chỉ rang', 'Món này đang có trong kế hoạch ngày 28/12. Xóa công thức sẽ bỏ món khỏi ngày đó.');
      await ask('Canh chua cá lóc', 'Món này đang có trong kế hoạch ngày 1/1, 2/1, 3/1, 4/1, 5/1 và 2 ngày nữa. Xóa công thức sẽ bỏ món khỏi những ngày đó.');
      await ask('Trứng chiên cà chua', 'Công thức sẽ mất khỏi danh sách và khỏi các bữa đã qua.');
      await ask('Thịt bò xào hành tây', 'Công thức sẽ mất khỏi danh sách.');
    });

    testWidgets('đang xem mà người khác xóa', (tester) async {
      final server = MealServer();
      await _openMeals(tester, server, recipes: true);
      await _tap(tester, find.text('Ba chỉ rang'));
      server.recipes.removeAt(3);
      await _tap(tester, find.byTooltip('Tùy chọn công thức'));
      await _tap(tester, find.text('Sửa công thức'));
      await tester.enterText(field('Tên món'), 'Ba chỉ kho');
      await _tap(tester, find.text('Lưu công thức'));
      await _tap(tester, find.byTooltip('Quay lại'));
      await _tap(tester, find.text('Bỏ và quay lại'));
      expect(find.text('Công thức này không còn nữa'), findsOneWidget);
      await _tap(tester, find.byTooltip('Quay lại'));
      expect(_rows(tester), hasLength(3));
    });
  });

  group('kế hoạch (FR-11)', () {
    testWidgets('mỗi ngày xếp sáng, trưa, tối; ngày trống nói rõ', (tester) async {
      final server = MealServer(meals: [mealJson(1, '2026-12-28', 'dinner', 1), mealJson(2, '2026-12-28', 'breakfast', 3), mealJson(3, '2026-12-28', 'lunch', 2, servings: 6)]);
      await _openMeals(tester, server);
      final top = [for (final t in ['Sáng · 4 người', 'Trưa · 6 người', 'Tối · 4 người']) tester.getTopLeft(find.text(t)).dy];
      expect(top, [...top]..sort());
      expect(find.text('Chưa có món'), findsNWidgets(6));
      await expectTouchTargets(tester);
    });

    testWidgets('thêm món: chọn ngày, bữa, số người, công thức; mở đúng tuần vừa thêm', (tester) async {
      final server = MealServer();
      await _openMeals(tester, server);
      await _tap(tester, find.byTooltip('Thêm món ngày 29/12'));
      expect(tester.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, 'Chọn một món')).onPressed, isNull);
      await expectTouchTargets(tester);
      await _tap(tester, find.text('Trưa'));
      await tester.drag(find.byType(DayPicker), const Offset(-400, 0));
      await tester.pumpAndSettle();
      await _tap(tester, _day('T2 4/1'));
      await _tap(tester, find.byTooltip('Bớt một người'));
      await _tap(tester, find.text('Ba chỉ rang'));
      await _tap(tester, find.text('Thêm vào kế hoạch'));
      expect(server.sent.single..remove('requestId'), {'call': 'POST /household/meals', 'date': '2027-01-04', 'meal': 'lunch', 'recipeId': 4, 'servings': 3});
      expect(find.text('Đã thêm Ba chỉ rang vào T2 4/1'), findsOneWidget);
      expect(find.text('3/1 đến 9/1'), findsOneWidget);
      expect(find.text('Trưa · 3 người'), findsOneWidget);
      await _tap(tester, find.byTooltip('Thêm món ngày 5/1'));
      expect(find.text('3 người'), findsOneWidget, reason: 'nhớ số người của lần trước');
    });

    testWidgets('xếp trùng thì báo; mất mạng rồi bấm lại không thành hai món', (tester) async {
      final server = MealServer();
      await _openMeals(tester, server);
      await _tap(tester, find.byTooltip('Thêm món ngày 27/12'));
      await _tap(tester, find.text('Canh chua cá lóc'));
      await _tap(tester, find.text('Thêm vào kế hoạch'));
      expect(find.text('Món này đã có trong bữa đó rồi'), findsOneWidget);
      await _tap(tester, find.text('Ba chỉ rang'));
      expect(find.text('Món này đã có trong bữa đó rồi'), findsNothing);
      server.dropNext = true;
      await _tap(tester, find.text('Thêm vào kế hoạch'));
      expect(find.textContaining('Không kết nối được máy chủ'), findsOneWidget);
      await _tap(tester, find.text('Thêm vào kế hoạch'));
      expect(server.meals, hasLength(5));
    });

    testWidgets('chưa có công thức nào: ghi ngay tại chỗ rồi xếp luôn', (tester) async {
      final server = MealServer(recipes: [], meals: []);
      await _openMeals(tester, server);
      await _tap(tester, find.byTooltip('Thêm món ngày 27/12'));
      expect(find.text('Chưa có công thức nào'), findsOneWidget);
      await _tap(tester, find.text('Thêm công thức'));
      await tester.enterText(field('Tên món'), 'Trứng luộc');
      await _tap(tester, find.text('Thêm nguyên liệu'));
      await _tap(tester, find.byTooltip('Thêm Trứng gà'));
      await _tap(tester, find.text('Thêm 1 nguyên liệu'));
      await _tap(tester, find.text('Lưu công thức'));
      await _tap(tester, find.text('Thêm vào kế hoạch'));
      expect(find.text('Trứng luộc'), findsOneWidget);
      expect(find.text('Tối · 4 người'), findsOneWidget);
    });

    testWidgets('từ công thức xếp vào kế hoạch: món chọn sẵn, đúng số người đang xem', (tester) async {
      final server = MealServer();
      await _openMeals(tester, server, recipes: true);
      await _tap(tester, find.text('Trứng chiên cà chua'));
      await _tap(tester, find.byTooltip('Thêm một người'));
      await _tap(tester, find.text('Thêm vào kế hoạch'));
      expect(_rows(tester).first, 'Trứng chiên cà chua');
      await _tap(tester, _day('T5 31/12'));
      await _tap(tester, find.text('Thêm vào kế hoạch'));
      expect(server.sent.single, containsPair('servings', 3));
      expect(find.text('Đã thêm Trứng chiên cà chua vào T5 31/12'), findsOneWidget);
      expect(find.text('27/12 đến 2/1'), findsOneWidget);
    });

    testWidgets('dời một bữa sang ngày mai rồi hoàn tác; tủ lạnh không đổi', (tester) async {
      final server = MealServer(items: [itemJson(1, 6, 800, 1, left: 3)]);
      await _openMeals(tester, server);
      await _tap(tester, find.text('Canh chua cá lóc').first);
      expect(find.text('Tối CN 27/12'), findsOneWidget);
      await expectTouchTargets(tester);
      await _tap(tester, _day('T2 28/12'));
      await _tap(tester, find.text('Lưu'));
      expect(find.text('Đã dời Canh chua cá lóc sang T2 28/12'), findsOneWidget);
      expect(server.meals[0], containsPair('date', '2026-12-28'));
      await _tap(tester, find.text('Hoàn tác'));
      expect(server.meals[0], allOf(containsPair('date', '2026-12-27'), containsPair('servings', 4)));
      expect(find.text('Đã đưa Canh chua cá lóc về CN 27/12'), findsOneWidget);
      expect([for (final s in server.sent) s['call']], everyElement('PUT /household/meals/1'));
      await openTab(tester, 'Tủ lạnh');
      expect(find.text('Cá lóc'), findsOneWidget);
    });

    testWidgets('đổi số người, bỏ bữa rồi hoàn tác, xem công thức theo số người của bữa', (tester) async {
      final server = MealServer();
      await _openMeals(tester, server);
      await _tap(tester, find.text('Thịt bò xào hành tây'));
      await _tap(tester, find.text('Lưu')); // chưa đổi gì thì chỉ đóng lại
      expect(server.sent, isEmpty);
      await _tap(tester, find.text('Thịt bò xào hành tây'));
      await _tap(tester, find.byTooltip('Thêm một người'));
      await _tap(tester, find.text('Lưu'));
      expect(find.text('Đã lưu Thịt bò xào hành tây'), findsOneWidget);
      expect(find.text('Tối · 7 người'), findsOneWidget);
      await _tap(tester, find.text('Thịt bò xào hành tây'));
      await _tap(tester, find.text('Bỏ khỏi kế hoạch'));
      expect(find.text('Thịt bò xào hành tây'), findsNothing);
      await _tap(tester, find.text('Hoàn tác'));
      expect(find.text('Tối · 7 người'), findsOneWidget);
      await _tap(tester, find.text('Thịt bò xào hành tây'));
      await _tap(tester, find.text('Xem công thức'));
      expect(find.text('7 người'), findsOneWidget);
      expect(_trailing(tester, 'Thịt bò thăn'), '875 g');
    });

    testWidgets('người khác vừa đổi hoặc vừa bỏ bữa đang mở', (tester) async {
      final server = MealServer();
      await _openMeals(tester, server);
      await _tap(tester, find.text('Thịt bò xào hành tây'));
      server.meals[2].addAll({'date': '2026-12-31', 'version': 2});
      await _tap(tester, find.byTooltip('Thêm một người'));
      await _tap(tester, find.text('Lưu'));
      expect(find.textContaining('vừa được đổi ở máy khác'), findsOneWidget);
      expect(find.text('Tối T5 31/12'), findsOneWidget);
      expect(find.text('6 người'), findsOneWidget);
      server.meals.removeAt(2);
      await _tap(tester, find.byTooltip('Thêm một người'));
      await _tap(tester, find.text('Lưu'));
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.textContaining('không còn trong kế hoạch'), findsOneWidget);
    });

    testWidgets('dời trùng thì báo; mất mạng thì báo và giữ nguyên', (tester) async {
      final server = MealServer();
      await _openMeals(tester, server);
      await _tap(tester, find.text('Canh chua cá lóc').first);
      await _tap(tester, _day('T4 30/12'));
      await _tap(tester, find.text('Lưu'));
      expect(find.text('Món này đã có trong bữa đó rồi'), findsOneWidget);
      server.offline = true;
      await _tap(tester, _day('T3 29/12'));
      await _tap(tester, find.text('Lưu'));
      expect(find.textContaining('Không kết nối được máy chủ'), findsOneWidget);
      await _tap(tester, find.text('Bỏ khỏi kế hoạch'));
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(server.meals[0]['date'], '2026-12-27');
      await tester.pump(const Duration(seconds: 60));
    });

    testWidgets('lật tới đúng 8 tuần trước thì dừng', (tester) async {
      await _openMeals(tester, MealServer());
      for (var i = 0; i < 8; i++) {
        await tester.tap(find.byTooltip('7 ngày trước'));
        await tester.pump();
      }
      expect(find.text('1/11 đến 7/11'), findsOneWidget);
      expect(tester.widget<AppIconButton>(find.widgetWithIcon(AppIconButton, tester.widget<Icon>(find.descendant(of: find.byTooltip('7 ngày trước'), matching: find.byType(Icon))).icon!)).onPressed, isNull);
    });
  });

  testWidgets('mở app lúc mất mạng vẫn xem được kế hoạch và công thức lần trước', (tester) async {
    final server = MealServer(), local = MemoryLocalStore();
    await _openMeals(tester, server, local: local);
    await tester.pumpWidget(const SizedBox());
    server.offline = true;
    await _openMeals(tester, server, local: local);
    expect(find.text('Chưa kết nối được máy chủ. Đây là kế hoạch tải từ lần trước.'), findsOneWidget);
    expect(find.text('Canh chua cá lóc'), findsNWidgets(2));
    await _tap(tester, find.text('Công thức'));
    await _tap(tester, find.text('Thịt bò xào hành tây'));
    expect(_trailing(tester, 'Thịt bò thăn'), '500 g');
    expect(find.text('Xào bò lửa lớn 2 phút, trút ra đĩa.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('vừa cập nhật app mà mất mạng: dữ liệu bản cũ chưa có công thức vẫn đọc được', (tester) async {
    final server = MealServer(items: [itemJson(1, 6, 800, 1, left: 3)]), local = MemoryLocalStore();
    await _openMeals(tester, server, local: local);
    await tester.pumpWidget(const SizedBox());
    local.saved.updateAll((name, text) {
      final json = jsonDecode(text) as Map<String, dynamic>;
      if (json['data'] case final Map<String, dynamic> data) data..remove('recipes')..remove('meals');
      return jsonEncode(json);
    });
    server.offline = true;
    await _openMeals(tester, server, local: local);
    expect(find.text('Chưa có món'), findsNWidgets(7));
    await openTab(tester, 'Tủ lạnh');
    expect(find.text('Cá lóc'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  // Tên dài nhất, 50 nguyên liệu, máy hẹp nhất, chữ to gấp đôi: tràn là kiểm thử tự báo lỗi.
  for (final (width, height) in [(320.0, 568.0), (390.0, 844.0), (844.0, 390.0)]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('không tràn: ${width.toInt()}x${height.toInt()}, chữ x$scale', (tester) async {
        final long = 'Canh chua cá lóc nấu kiểu miền Tây có bông điên điển và rau nhút ăn kèm nước mắm ớt cay của bà ngoại'.substring(0, 100);
        final catalog = catalogJson();
        final foods = (catalog['foods'] as List).cast<Map<String, dynamic>>();
        for (var i = 0; i < 40; i++) {
          foods.add({...foods[0], 'id': 200 + i, 'name': 'Nguyên liệu tự thêm có tên rất dài số $i', 'isPrivate': true});
        }
        final steps = [for (var i = 0; i < 15; i++) 'Bước này viết dài để xem chữ có xuống dòng đúng chỗ không, thử với chữ to'].join('\n');
        final server = MealServer(
          catalog: catalog,
          recipes: [recipeJson(1, long, [for (final f in foods) (f['id'] as int, 999999.999, 1)], servings: 100, steps: steps)],
          meals: [for (final (i, t) in ['breakfast', 'lunch', 'dinner'].indexed) mealJson(i + 1, '2026-12-27', t, 1, servings: 100)],
        );
        usePhone(tester, width: width, height: height, textScale: scale);
        await openApp(tester, server: server);
        await openTab(tester, 'Bữa ăn');
        await expectTouchTargets(tester);
        if (height < 400 && scale > 1) return expect(tester.takeException(), isNull); // app khóa màn dọc, nằm ngang chữ to thì chỉ cần không vỡ
        Future<void> tapTop(Finder f) async {
          for (var i = 0; i < 5 && f.evaluate().isEmpty; i++) {
            await tester.drag(find.byType(Scrollable).hitTestable().last, const Offset(0, -80));
            await tester.pumpAndSettle();
          }
          await tester.ensureVisible(f.first);
          await tester.pumpAndSettle();
          await tester.tapAt(tester.getTopLeft(f.first) + const Offset(6, 6));
          await tester.pumpAndSettle();
        }

        await tapTop(find.text(long));
        await expectTouchTargets(tester);
        await _tap(tester, find.byTooltip('Đóng'));
        await tapVisible(tester, find.byTooltip('Thêm món ngày 28/12'));
        await expectTouchTargets(tester);
        await _tap(tester, find.byTooltip('Quay lại'));
        await _tap(tester, find.text('Công thức'));
        await expectTouchTargets(tester);
        await tapTop(find.text(long));
        await expectTouchTargets(tester);
        await tester.fling(find.byType(ListView).hitTestable(), const Offset(0, -4000), 8000);
        await tester.pumpAndSettle();
        await _tap(tester, find.byTooltip('Tùy chọn công thức'));
        await expectTouchTargets(tester);
        await tapVisible(tester, find.text('Sửa công thức'));
        await expectTouchTargets(tester);
        await tapVisible(tester, find.text('Thịt bò thăn'));
        await expectTouchTargets(tester);
        await _tap(tester, find.byTooltip('Đóng'));
        await tester.fling(find.byType(ListView).hitTestable(), const Offset(0, -9000), 9000);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
