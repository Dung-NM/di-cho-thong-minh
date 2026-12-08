import 'dart:async';
import 'dart:convert';

import 'package:di_cho_thong_minh/data/catalog.dart';
import 'package:di_cho_thong_minh/data/home_store.dart';
import 'package:di_cho_thong_minh/ui/buttons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'shop_server.dart';
import 'support.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Cà chua giao cho Lan (người đang dùng máy), thịt bò cho Minh, hành tây và gà chưa giao; trứng do Hoa mua.
ShopServer _shared() {
  final list = weekendList(), items = (list['items'] as List).cast<Map<String, dynamic>>();
  items[0]['assignedTo'] = 1;
  items[2]['assignedTo'] = 2;
  items[4]['bought'] = boughtJson(12, price: 42000, by: 3);
  return ShopServer(lists: [list]);
}

Future<void> _openList(WidgetTester tester, ShopServer server) async {
  await openApp(tester, server: server);
  await _tap(tester, find.text('Đi chợ cuối tuần'));
}

/// Máy chủ giả giữ câu hỏi chờ thay đổi cho tới khi kiểm thử báo.
class _Live {
  _Live() {
    server.on['GET /household/changes'] = (_) {
      asked.add(server.query['since']!);
      return (_answer = Completer<http.Response>()).future;
    };
  }

  final server = ShopServer(), asked = <String>[];
  late Completer<http.Response> _answer;

  void reply(String rev) => _answer.complete(jsonResponse({'data': {'rev': rev}}));
}

Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 200 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(done(), isTrue);
}

void main() {
  setUpAll(loadFonts);

  group('chờ thay đổi của người khác', () {
    test('người khác đổi thì lấy dữ liệu mới rồi chờ tiếp theo số mới; hết giờ mà không có gì thì chỉ hỏi lại', () async {
      final live = _Live(), s = live.server;
      var others = 0;
      final store = HomeStore(s.api, MemoryLocalStore(), owner: '1-1', onOthersChanged: () => others++);
      s.api.token = 'the';
      await store.start();
      store.watch().ignore();
      await _until(() => live.asked.length == 1);
      expect(live.asked, ['so-1']);

      live.reply('so-1'); // hết giờ
      await _until(() => live.asked.length == 2);
      expect(s.count('GET /household/data'), 1);

      s.list(1)['name'] = 'Chợ sáng';
      s.rev = 'so-2';
      live.reply('so-2');
      await _until(() => live.asked.length == 3);
      expect([store.lists.first.name, live.asked.last, others], ['Chợ sáng', 'so-2', 1]);

      // Máy này vừa đổi: câu trả lời của lần đổi đã mang số mới nên không lấy lại nữa.
      s.rev = 'so-3';
      final change = store.renameList(1, 'Chợ chiều');
      live.reply('so-3');
      await change;
      await _until(() => live.asked.length == 4);
      expect([s.count('GET /household/data'), live.asked.last, others], [2, 'so-3', 1]);

      store.stopWatching();
      live.reply('so-9');
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect([live.asked.length, s.count('GET /household/data')], [4, 2]);
      store.dispose();
    });

    test('bị xóa khỏi nhà trong lúc chờ thì báo ngay', () async {
      final live = _Live();
      var left = false;
      final store = HomeStore(live.server.api, MemoryLocalStore(), owner: '1-1', onLeftHousehold: () => left = true);
      live.server.api.token = 'the';
      await store.start();
      store.watch().ignore();
      await _until(() => live.asked.length == 1);
      live._answer.complete(errorResponse(403, 'no_household', 'Bạn không còn trong gia đình nào'));
      await _until(() => left);
      store.dispose();
    });
  });

  testWidgets('danh sách ghi ai mua, lọc được phần của tôi và món chưa giao', (tester) async {
    usePhone(tester, height: 1200);
    await _openList(tester, _shared());
    expect(find.text('Bạn mua'), findsOneWidget);
    expect(find.text('Minh mua'), findsOneWidget);
    await _tap(tester, find.text('Đã mua 1 món'));
    expect(find.text('42.000 đ · Hoa đã mua'), findsOneWidget);
    await _tap(tester, find.text('Phần của tôi (1)'));
    expect(find.text('Cà chua'), findsOneWidget);
    expect(find.text('Thịt bò thăn'), findsNothing);
    await expectTouchTargets(tester);
    await _tap(tester, find.byTooltip('Đánh dấu đã mua Cà chua'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Bạn không còn món nào phải mua.'), findsOneWidget);
    expect(find.textContaining('Đã mua đủ'), findsNothing); // người khác còn món
    await _tap(tester, find.text('Chưa giao (2)'));
    expect(find.text('Hành tây'), findsOneWidget);
  });

  testWidgets('chủ hộ chia việc mua: chọn người, chạm món, giao cả loại; chỉ gửi phần thay đổi', (tester) async {
    usePhone(tester, height: 1200);
    final server = _shared();
    await _openList(tester, server);
    await _tap(tester, find.byTooltip('Tùy chọn danh sách'));
    await _tap(tester, find.text('Chia việc mua'));
    expect(find.text('Trứng gà'), findsNothing); // đã mua rồi
    await expectTouchTargets(tester);
    await _tap(tester, find.text('Thịt bò thăn')); // đang của Minh, chạm nữa là thôi
    await _tap(tester, find.text('Cả loại').first);
    await _tap(tester, find.text('Tôi').first);
    await _tap(tester, find.text('Thịt gà ta'));
    await _tap(tester, find.widgetWithText(PrimaryButton, 'Lưu'));
    final sent = server.sent.last;
    expect(sent['call'], 'PUT /household/lists/1/assign');
    expect({for (final i in sent['items'] as List) (i as Map)['itemId']: i['userId']}, {11: 2, 12: 2, 13: null, 14: 1});
    expect(find.text('Đã chia việc mua'), findsOneWidget);
    expect(find.text('Minh mua'), findsNWidgets(2));
  });

  testWidgets('thành viên và nhà một người không thấy nút chia việc', (tester) async {
    usePhone(tester);
    await _openList(tester, _shared()..isOwner = false);
    await _tap(tester, find.byTooltip('Tùy chọn danh sách'));
    expect(find.text('Lưu tên'), findsOneWidget);
    expect(find.text('Chia việc mua'), findsNothing);
  });

  test('cách bảo quản: câu của món trước, rồi của loại, kèm nơi để được lâu nhất', () {
    final j = jsonDecode(jsonEncode(catalogJson())) as Map<String, dynamic>;
    final foods = (j['foods'] as List).cast<Map<String, dynamic>>(), categories = (j['categories'] as List).cast<Map<String, dynamic>>();
    final beef = foods.firstWhere((f) => f['name'] == 'Thịt bò thăn');
    final category = categories.firstWhere((c) => c['id'] == beef['categoryId'])
      ..['needsExpiry'] = true
      ..['days'] = {'cool': 3, 'freezer': 120, 'pantry': null};
    beef['own'] = null;
    String? advice() {
      final c = Catalog.fromJson(j);
      return c.storageAdvice(c.foodOf(beef['id'] as int));
    }

    expect(advice(), 'Để được lâu nhất ở ngăn đá, khoảng 120 ngày.');
    category['tip'] = 'Bọc kín.';
    expect(advice(), 'Bọc kín. Để được lâu nhất ở ngăn đá, khoảng 120 ngày.');
    beef['tip'] = 'Thái miếng.';
    category['days'] = {'cool': 3, 'freezer': null, 'pantry': null};
    expect(advice(), 'Thái miếng.');
  });

  for (final (width, height, scale) in [(320.0, 568.0, 1.0), (320.0, 568.0, 2.0), (390.0, 844.0, 1.3), (600.0, 960.0, 1.0)]) {
    testWidgets('không tràn: ${width.toInt()}x${height.toInt()}, chữ x$scale', (tester) async {
      usePhone(tester, width: width, height: height, textScale: scale);
      await _openList(tester, _shared());
      await expectTouchTargets(tester);
      await _tap(tester, find.byTooltip('Tùy chọn danh sách'));
      await expectTouchTargets(tester);
      await tester.ensureVisible(find.text('Chia việc mua'));
      await _tap(tester, find.text('Chia việc mua'));
      await expectTouchTargets(tester);
      await tester.drag(find.byType(ListView).hitTestable().last, const Offset(0, -900));
      await tester.pumpAndSettle();
      await expectTouchTargets(tester);
    });
  }
}
