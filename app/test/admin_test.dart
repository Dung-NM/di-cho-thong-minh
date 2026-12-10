import 'package:di_cho_thong_minh/ui/buttons.dart';
import 'package:di_cho_thong_minh/ui/inputs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

Map<String, dynamic> accountJson(int id, String name, {String? email, bool isAdmin = false, bool verified = true, bool locked = false, String? household = 'Nhà mình', bool isOwner = false, int size = 3}) => {
  'id': id, 'name': name, 'email': email ?? 'nguoi$id@example.com', 'isAdmin': isAdmin, 'verified': verified, 'locked': locked, 'createdAt': '2026-12-03T05:00:00.000Z', //
  'household': household, 'isOwner': isOwner, 'householdSize': household == null ? 0 : size,
};

List<Map<String, dynamic>> someAccounts() => [
  accountJson(6, 'Tuấn', verified: false, household: null), accountJson(5, 'Bình', locked: true, household: 'Nhà Bình', isOwner: true, size: 1), //
  accountJson(4, 'Phúc', isAdmin: true, household: null), accountJson(2, 'Minh'), accountJson(1, 'Lan', email: 'lan@example.com', isAdmin: true, isOwner: true),
];

const _recipe = {
  'type': 'recipe', 'id': 31, 'name': 'Bò kho gừng', 'state': 'new', 'note': null, 'createdAt': '2026-12-26T05:00:00.000Z', 'version': 4, 'servings': 2, 'steps': '', //
  'ingredients': [{'name': 'Thịt bò thăn', 'quantity': 5000, 'unit': 'g'}, {'name': 'Hành tây', 'quantity': 0.5, 'unit': 'củ'}],
  'doubts': ['Chưa có cách nấu', 'Thịt bò thăn: 5.000 g cho 2 người là nhiều bất thường'],
};
const _food = {'type': 'food', 'id': 41, 'name': 'Rau den', 'state': 'new', 'createdAt': '2026-12-25T05:00:00.000Z', 'categoryId': 5, 'category': 'Trái cây', 'unit': 'bó'};

Map<String, dynamic> someReviews(String state) => {
  'counts': {'new': 2, 'ok': 1, 'hidden': 1},
  'items': switch (state) {
    'ok' => [{..._food, 'id': 42, 'name': 'Lá lốt', 'state': 'ok'}],
    'hidden' => [{..._recipe, 'id': 32, 'state': 'hidden', 'note': 'Lượng thịt quá lớn', 'steps': 'Ướp thịt\nKho nhỏ lửa', 'doubts': <String>[]}],
    _ => [_recipe, _food],
  },
};

Map<String, dynamic> someHealth({bool quiet = false}) => {
  'startedAt': '2026-12-27T01:00:00.000Z', 'count': quiet ? 0 : 1284, 'failed': quiet ? 0 : 1, 'average': 12.4, 'p95': 41.8, 'database': 0.7, 'memory': 187 * 1024 * 1024, //
  'totals': {'users': 5, 'households': 2, 'lists': 14, 'items': 63, 'bytes': 24 * 1024 * 1024},
  'routes': quiet ? <Object>[] : [
    {'route': 'GET /household/data', 'count': 912, 'average': 14.2, 'p95': 39.6, 'max': 120.4, 'failed': 0},
    {'route': 'POST /household/ideas', 'count': 6, 'average': 1420.5, 'p95': 2210, 'max': 2300, 'failed': 1},
    {'route': 'PUT /household/lists/:id/items/:itemId', 'count': 88, 'average': 6.1, 'p95': 9.4, 'max': 20, 'failed': 0},
  ],
  'errors': quiet ? <Object>[] : [{'at': '2026-12-27T02:05:00.000Z', 'route': 'POST /household/ideas', 'kind': 'TypeError', 'where': 'services/ideas.js:64'}],
};

FakeServer adminDesk([List<Map<String, dynamic>>? sent]) {
  final server = FakeServer(me: snapshot(isAdmin: true, household: householdJson()));
  server.on['GET /admin/users'] = (_) {
    final q = server.query['q']!, state = server.query['state'];
    final users = [for (final u in someAccounts()) if ((u['name'] as String).toLowerCase().contains(q) && (state != 'locked' || u['locked'] as bool) && (state != 'unverified' || !(u['verified'] as bool))) u];
    return jsonResponse({'data': {'total': q.isEmpty && state == null ? 240 : users.length, 'users': users}});
  };
  server.on['GET /admin/reviews'] = (_) => jsonResponse({'data': someReviews(server.query['state']!)});
  server.on['GET /admin/health'] = (_) => jsonResponse({'data': someHealth()});
  server.fallback = (key, body) {
    if (!key.contains('/admin/')) return null;
    sent?.add({'call': key, ...body});
    return jsonResponse({'data': <String, dynamic>{}});
  };
  return server;
}

Future<void> openAdmin(WidgetTester tester, FakeServer server, String title) async {
  await openApp(tester, server: server);
  await openTab(tester, 'Gia đình');
  await tapVisible(tester, find.text(title));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);

  group('tài khoản', () {
    testWidgets('tìm khi ngừng gõ, lọc người đang khóa; nhiều quá thì nói đang hiện bao nhiêu', (tester) async {
      usePhone(tester, height: 1200);
      final server = adminDesk();
      await openAdmin(tester, server, 'Tài khoản');
      expect(find.textContaining('Đang hiện 5 trong 240 tài khoản'), findsOneWidget);
      expect(find.text('Nhà Bình · chủ hộ · 1 người'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'mi');
      await tester.enterText(find.byType(TextField), 'minh');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(server.count('GET /admin/users'), 2);
      expect(find.text('nguoi2@example.com'), findsOneWidget);
      expect(find.text('Bình'), findsNothing);
      await _tap(tester, find.widgetWithText(ChoicePill, 'Đang khóa'));
      expect(find.text('Không có tài khoản nào khớp.'), findsOneWidget);
    });

    testWidgets('tạo, sửa, khóa, xóa: gửi đúng và báo lại; xóa chủ hộ thì nói rõ nhà sẽ ra sao', (tester) async {
      usePhone(tester, height: 1200);
      final sent = <Map<String, dynamic>>[];
      await openAdmin(tester, adminDesk(sent), 'Tài khoản');

      await _tap(tester, find.widgetWithText(PrimaryButton, 'Tạo tài khoản'));
      await tester.enterText(field('Tên'), 'Hải');
      await _tap(tester, find.widgetWithText(PrimaryButton, 'Tạo tài khoản'));
      expect(find.textContaining('Email chưa đúng'), findsOneWidget);
      expect(sent, isEmpty);
      await tester.enterText(field('Email'), 'hai@example.com');
      await _tap(tester, find.widgetWithText(PrimaryButton, 'Tạo tài khoản'));
      expect(sent.last, {'call': 'POST /admin/users', 'name': 'Hải', 'email': 'hai@example.com'});
      expect(find.text('Đã tạo tài khoản cho Hải'), findsOneWidget);

      await _tap(tester, find.text('Minh'));
      await tester.enterText(field('Tên'), 'Minh Trần');
      await _tap(tester, find.widgetWithText(PrimaryButton, 'Lưu'));
      expect(sent.last, {'call': 'PUT /admin/users/2', 'name': 'Minh Trần', 'email': 'nguoi2@example.com'});

      await _tap(tester, find.text('Minh'));
      await _tap(tester, find.text('Khóa tài khoản'));
      await _tap(tester, find.text('Để sau'));
      expect(sent.length, 2);
      await _tap(tester, find.text('Khóa tài khoản'));
      await _tap(tester, find.text('Khóa tài khoản').last);
      expect(sent.last, {'call': 'PUT /admin/users/2/locked', 'locked': true});

      await _tap(tester, find.text('Bình'));
      await _tap(tester, find.text('Xóa tài khoản'));
      expect(find.textContaining('Nhà Bình chỉ có một người'), findsOneWidget);
      await _tap(tester, find.text('Xóa hẳn'));
      expect(sent.last, {'call': 'DELETE /admin/users/5'});
      expect(find.text('Đã xóa Bình'), findsOneWidget);

      await _tap(tester, find.text('Bình'));
      await _tap(tester, find.text('Mở khóa')); // mở khóa thì không cần hỏi lại
      expect(sent.last, {'call': 'PUT /admin/users/5/locked', 'locked': false});
    });

    testWidgets('không tự khóa hay xóa mình; quản trị viên khác chỉ xem được', (tester) async {
      usePhone(tester, height: 1200);
      await openAdmin(tester, adminDesk(), 'Tài khoản');
      await _tap(tester, find.text('Lan'));
      expect(find.text('Tài khoản của bạn'), findsOneWidget);
      expect(find.text('Xóa tài khoản'), findsNothing);
      await _tap(tester, find.byTooltip('Quay lại'));
      await _tap(tester, find.text('Phúc'));
      expect(find.textContaining('quản trị viên khác'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await _tap(tester, find.text('Đóng'));
      expect(find.text('Phúc'), findsOneWidget);
    });
  });

  group('duyệt nội dung', () {
    testWidgets('công thức: thấy chỗ đáng ngờ, ẩn phải ghi lý do', (tester) async {
      usePhone(tester, height: 1200);
      final sent = <Map<String, dynamic>>[];
      await openAdmin(tester, adminDesk(sent), 'Duyệt nội dung');
      expect(find.text('2 chỗ cần xem lại'), findsOneWidget);
      await _tap(tester, find.text('Bò kho gừng'));
      expect(find.textContaining('nhiều bất thường'), findsOneWidget);
      expect(find.text('0,5 củ'), findsOneWidget);
      await _tap(tester, find.text('Ẩn'));
      await _tap(tester, find.text('Ẩn công thức'));
      expect(find.text('Ghi lý do để người nhập biết mà sửa'), findsOneWidget);
      await tester.enterText(field('Lý do'), 'Thịt quá nhiều');
      await _tap(tester, find.text('Ẩn công thức'));
      expect(sent.single, {'call': 'PUT /admin/reviews/recipe/31', 'state': 'hidden', 'version': 4, 'note': 'Thịt quá nhiều'});
      expect(find.text('Đã ẩn Bò kho gừng'), findsOneWidget);
    });

    testWidgets('thực phẩm: sửa tên, loại rồi duyệt; mục đang ẩn cho dùng lại', (tester) async {
      usePhone(tester, height: 1200);
      final sent = <Map<String, dynamic>>[];
      await openAdmin(tester, adminDesk(sent), 'Duyệt nội dung');
      await _tap(tester, find.text('Rau den'));
      await tester.enterText(field('Tên thực phẩm'), 'Rau dền');
      await _tap(tester, find.text('Rau củ'));
      await _tap(tester, find.widgetWithText(PrimaryButton, 'Duyệt'));
      expect(sent.last, {'call': 'PUT /admin/reviews/food/41', 'state': 'ok', 'name': 'Rau dền', 'categoryId': 1});
      await _tap(tester, find.text('Đang ẩn (1)'));
      await _tap(tester, find.text('Bò kho gừng'));
      expect(find.text('Đang ẩn vì: Lượng thịt quá lớn'), findsOneWidget);
      await _tap(tester, find.text('Cho dùng lại'));
      expect(sent.last['state'], 'ok');
    });

    testWidgets('người nhập vừa sửa thì quay về danh sách và nói rõ', (tester) async {
      usePhone(tester, height: 1200);
      final server = adminDesk()..on['PUT /admin/reviews/recipe/31'] = (_) => errorResponse(409, 'changed', 'Công thức vừa được người nhập sửa.');
      await openAdmin(tester, server, 'Duyệt nội dung');
      await _tap(tester, find.text('Bò kho gừng'));
      await _tap(tester, find.widgetWithText(PrimaryButton, 'Duyệt'));
      expect(find.text('Công thức vừa được người nhập sửa.'), findsOneWidget);
      expect(find.text('Chờ duyệt (2)'), findsOneWidget);
    });
  });

  testWidgets('hiệu suất: số liệu, đường dẫn chậm, lỗi; làm mới; lúc chưa có gì', (tester) async {
    usePhone(tester, height: 2000);
    final server = adminDesk();
    await openAdmin(tester, server, 'Hiệu suất máy chủ');
    expect(find.text('1.284'), findsOneWidget);
    expect(find.text('6 lần · trung bình 1,4 giây · 95% dưới 2,2 giây · 1 lỗi'), findsOneWidget);
    expect(find.text('Chậm'), findsOneWidget);
    expect(find.textContaining('TypeError · services/ideas.js:64'), findsOneWidget);
    server.on['GET /admin/health'] = (_) => jsonResponse({'data': someHealth(quiet: true)});
    await _tap(tester, find.byTooltip('Làm mới'));
    expect(find.text('Không có lỗi nào từ lúc bật máy chủ.'), findsOneWidget);
  });

  testWidgets('không tải được thì báo và thử lại được', (tester) async {
    usePhone(tester);
    final server = adminDesk(), works = server.on['GET /admin/health']!;
    server.on['GET /admin/health'] = (_) => http.Response('', 502);
    await openAdmin(tester, server, 'Hiệu suất máy chủ');
    expect(find.text('Chưa tải được'), findsOneWidget);
    server.on['GET /admin/health'] = works;
    await _tap(tester, find.text('Thử lại'));
    expect(find.text('Lỗi gần đây', skipOffstage: false), findsWidgets);
  });

  testWidgets('công thức nhà bị ẩn: thấy lý do, chỉ còn nút sửa, không chọn vào kế hoạch được', (tester) async {
    usePhone(tester, height: 1200);
    final data = fridgeJson()..['recipes'] = [
      {'id': 71, 'name': 'Bò kho gừng', 'servings': 2, 'steps': '', 'kind': null, 'version': 2, 'hidden': true, 'note': 'Lượng thịt quá lớn', 'ingredients': [{'foodId': 1, 'quantity': 5000, 'unitId': 1}]},
    ];
    await openApp(tester, server: FakeServer()..on['GET /household/data'] = (_) => jsonResponse({'data': data}));
    await openTab(tester, 'Bữa ăn');
    await _tap(tester, find.text('Công thức'));
    expect(find.text('Bị ẩn'), findsOneWidget);
    await _tap(tester, find.text('Bò kho gừng'));
    expect(find.textContaining('Lượng thịt quá lớn'), findsOneWidget);
    expect(find.text('Thêm vào kế hoạch'), findsNothing);
    expect(find.widgetWithText(PrimaryButton, 'Sửa công thức'), findsOneWidget);
  });

  for (final (width, height, scale) in [(320.0, 568.0, 1.0), (320.0, 568.0, 2.0), (390.0, 844.0, 1.3), (600.0, 960.0, 1.0)]) {
    for (final (title, rows) in [('Tài khoản', ['Bình', 'Tuấn']), ('Duyệt nội dung', ['Bò kho gừng', 'Rau den']), ('Hiệu suất máy chủ', <String>[])]) {
      testWidgets('không tràn: $title, ${width.toInt()}x${height.toInt()}, chữ x$scale', (tester) async {
        usePhone(tester, width: width, height: height, textScale: scale);
        await openAdmin(tester, adminDesk(), title);
        await expectTouchTargets(tester);
        for (final row in rows) {
          await tapVisible(tester, find.text(row));
          await expectTouchTargets(tester);
          await tester.drag(find.byType(ListView).hitTestable().last, const Offset(0, -900));
          await tester.pumpAndSettle();
          await expectTouchTargets(tester);
          await _tap(tester, find.byTooltip('Quay lại'));
        }
        await tester.drag(find.byType(ListView).hitTestable().last, const Offset(0, -900));
        await tester.pumpAndSettle();
        await expectTouchTargets(tester);
      });
    }
  }
}
