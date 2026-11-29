import 'package:di_cho_thong_minh/ui/panels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'meal_server.dart';
import 'support.dart';

List<String> _rows(WidgetTester t) => [for (final r in t.widgetList<ListRow>(find.byType(ListRow).hitTestable())) r.title];

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester, FakeServer server) async {
  usePhone(tester, height: 1100);
  await openApp(tester, server: server);
  await openTab(tester, 'Bữa ăn');
  await _tap(tester, find.text('Công thức'));
}

/// Máy chủ giả cho quản trị viên sửa kho công thức có sẵn.
FakeServer _admin(List<Map<String, dynamic>> recipes, List<Map<String, dynamic>> sent) {
  final server = MealServer(recipes: [], meals: [], library: recipes)..me = snapshot(isAdmin: true, household: householdJson());
  final before = server.fallback!;
  server.fallback = (key, body) {
    if (!key.contains('/admin/recipes')) return before(key, body);
    if (key != 'GET /admin/recipes') sent.add({'call': key, ...body});
    if (body['name'] == 'Phở bò' && key.startsWith('POST')) return errorResponse(409, 'duplicate', 'Đã có công thức “Phở bò”', field: 'name');
    return jsonResponse({'data': {'recipes': recipes}});
  };
  return server;
}

Future<void> _openAdmin(WidgetTester tester, FakeServer server) async {
  usePhone(tester, height: 1100);
  await openApp(tester, server: server);
  await openTab(tester, 'Gia đình');
  await tapVisible(tester, find.text('Công thức có sẵn'));
}

void main() {
  setUpAll(loadFonts);

  testWidgets('lọc theo ngăn: của nhà, có sẵn, yêu thích, phổ biến', (tester) async {
    final server = MealServer(library: someLibrary());
    await _open(tester, server);
    expect(_rows(tester), ['Ba chỉ rang', 'Canh chua cá lóc', 'Canh trứng cà chua', 'Gà kho gừng', 'Phở bò', 'Thịt bò xào hành tây', 'Trứng chiên cà chua']);
    expect(find.text('4 người · 2 nguyên liệu · có sẵn'), findsNWidgets(3));
    await expectTouchTargets(tester);
    await _tap(tester, find.text('Của nhà'));
    expect(_rows(tester), hasLength(4));
    await _tap(tester, find.text('Có sẵn'));
    expect(_rows(tester), ['Canh trứng cà chua', 'Gà kho gừng', 'Phở bò']);
    await _tap(tester, find.text('Phổ biến'));
    expect(_rows(tester), ['Phở bò', 'Gà kho gừng'], reason: 'nhiều nhà nấu đứng trước');
    expect(find.text('3 nhà đang nấu'), findsOneWidget);
    await _tap(tester, find.text('Yêu thích'));
    expect(find.textContaining('bấm hình trái tim'), findsOneWidget);
  });

  testWidgets('nhà mới chưa ghi công thức nào vẫn thấy và xếp được món có sẵn', (tester) async {
    final server = MealServer(recipes: [], meals: [], library: someLibrary());
    await _open(tester, server);
    await _tap(tester, find.text('Gà kho gừng'));
    expect(find.text('Món mặn · Công thức có sẵn · 1 nhà đang nấu'), findsOneWidget);
    await expectTouchTargets(tester);
    await _tap(tester, find.text('Thêm vào kế hoạch'));
    await _tap(tester, find.text('Thêm vào kế hoạch').last);
    expect(server.meals.single['recipeId'], 502);
    expect(find.text('Gà kho gừng'), findsOneWidget);
  });

  testWidgets('đánh dấu và bỏ yêu thích', (tester) async {
    final server = MealServer(library: someLibrary());
    await _open(tester, server);
    await _tap(tester, find.text('Phở bò'));
    await _tap(tester, find.byTooltip('Thêm vào yêu thích'));
    expect(server.favourites, [501]);
    expect(find.text('Đã thêm vào Yêu thích'), findsOneWidget);
    await _tap(tester, find.byTooltip('Quay lại'));
    expect(find.bySemanticsLabel(RegExp('Yêu thích')), findsWidgets);
    await _tap(tester, find.text('Yêu thích'));
    expect(_rows(tester), ['Phở bò']);
    await _tap(tester, find.text('Phở bò'));
    server.offline = true;
    await _tap(tester, find.byTooltip('Bỏ khỏi yêu thích'));
    expect(server.favourites, [501]);
    expect(find.byTooltip('Bỏ khỏi yêu thích'), findsOneWidget, reason: 'mất mạng thì chưa đổi');
    server.offline = false;
    await _tap(tester, find.byTooltip('Bỏ khỏi yêu thích'));
    expect(server.favourites, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('món có sẵn không xóa được, sửa thì thành bản của nhà', (tester) async {
    final server = MealServer(library: someLibrary());
    await _open(tester, server);
    await _tap(tester, find.text('Phở bò'));
    await _tap(tester, find.byTooltip('Tùy chọn công thức'));
    expect(find.text('Xóa công thức'), findsNothing);
    await expectTouchTargets(tester);
    await _tap(tester, find.text('Sửa thành bản của nhà'));
    expect(find.text('Lưu thành bản của nhà'), findsOneWidget);
    await tester.enterText(field('Tên món'), 'Phở bò nhà mình');
    await _tap(tester, find.text('Món rau'));
    await _tap(tester, find.text('Lưu công thức'));
    expect(server.recipes.last, allOf(containsPair('name', 'Phở bò nhà mình'), containsPair('kind', 'vegetable')));
    expect(find.text('Phở bò nhà mình'), findsOneWidget);
    expect(find.text('Món rau'), findsOneWidget);
  });

  testWidgets('quản trị viên: thêm, trùng tên, ẩn, xóa', (tester) async {
    final sent = <Map<String, dynamic>>[];
    final server = _admin(someLibrary(), sent);
    await _openAdmin(tester, server);
    expect(_rows(tester), ['Canh trứng cà chua', 'Gà kho gừng', 'Phở bò']);
    expect(find.text('Món một tô · 3 nhà đang nấu'), findsOneWidget);
    await expectTouchTargets(tester);

    await _tap(tester, find.text('Phở bò'));
    expect(find.text('Mọi nhà đều thấy'), findsOneWidget);
    expect(find.text('Xóa công thức này'), findsNothing, reason: 'đang có nhà dùng');
    await _tap(tester, find.text('Ẩn công thức này'));
    expect(sent.single, {'call': 'PUT /admin/recipes/501/hidden', 'hidden': true});
    expect(find.text('Đã ẩn, nhà nào đang xếp món này vẫn giữ nguyên'), findsOneWidget);

    await _tap(tester, find.text('Canh trứng cà chua'));
    await _tap(tester, find.text('Xóa công thức này'));
    await _tap(tester, find.text('Xóa hẳn'));
    expect(sent.last, {'call': 'DELETE /admin/recipes/503'});

    await _tap(tester, find.text('Thêm công thức'));
    await tester.enterText(field('Tên món'), 'Phở bò');
    await _tap(tester, find.text('Thêm nguyên liệu'));
    await tester.enterText(find.byType(TextField), 'khong co mon nay');
    await tester.pumpAndSettle();
    expect(find.text('Thêm món này vào danh mục thực phẩm trước, rồi quay lại chọn.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'bo than');
    await tester.pumpAndSettle();
    await _tap(tester, find.byTooltip('Thêm Thịt bò thăn'));
    await _tap(tester, find.text('Thêm 1 nguyên liệu'));
    await _tap(tester, find.text('Lưu công thức'));
    expect(find.text('Đã có công thức “Phở bò”'), findsOneWidget);
    await tester.enterText(field('Tên món'), 'Bò áp chảo');
    await _tap(tester, find.text('Lưu công thức'));
    expect(sent.last, {'call': 'POST /admin/recipes', 'name': 'Bò áp chảo', 'servings': 4, 'steps': '', 'ingredients': [{'foodId': 1, 'quantity': 500, 'unitId': 1}]});
    expect(find.text('Đã lưu Bò áp chảo'), findsOneWidget);
  });

  testWidgets('người thường không thấy phần quản trị', (tester) async {
    usePhone(tester);
    await openApp(tester, server: MealServer());
    await openTab(tester, 'Gia đình');
    expect(find.text('Quản trị'), findsNothing);
  });

  for (final (width, height, scale) in [(320.0, 568.0, 2.0), (320.0, 568.0, 1.0), (390.0, 844.0, 1.3)]) {
    testWidgets('không tràn: ${width.toInt()}, chữ x$scale', (tester) async {
      final server = _admin([sharedJson(501, 'Canh chua cá lóc nấu kiểu miền Tây có bông điên điển và rau nhút ăn kèm nước mắm ớt', [(1, 400, 1)], homes: 1200, hidden: true)], []);
      usePhone(tester, width: width, height: height, textScale: scale);
      await openApp(tester, server: server);
      await openTab(tester, 'Gia đình');
      await tapVisible(tester, find.text('Công thức có sẵn'));
      await expectTouchTargets(tester);
      await tester.tapAt(tester.getTopLeft(find.textContaining('Canh chua')) + const Offset(6, 6)); // chữ to thì tên dài quá màn hình
      await tester.pumpAndSettle();
      await expectTouchTargets(tester);
      await tester.fling(find.byType(ListView).hitTestable().last, const Offset(0, -9000), 9000);
      await tester.pumpAndSettle();
      await expectTouchTargets(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
