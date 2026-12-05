import 'dart:async';

import 'package:di_cho_thong_minh/ui/buttons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

final _token = jsonResponse({'data': {'token': 'moi'}});

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
}

Future<void> _tapButton(WidgetTester tester, String label) => _tap(tester, find.widgetWithText(PrimaryButton, label));

void main() {
  setUpAll(loadFonts);

  testWidgets('đăng nhập đúng thì vào app và phiên được lưu lại', (tester) async {
    usePhone(tester);
    final server = FakeServer();
    Map<String, dynamic>? sent;
    server.on['POST /auth/login'] = (b) {
      sent = b;
      return _token;
    };
    final store = MemoryTokenStore();
    await openApp(tester, server: server, store: store);
    await tester.enterText(field('Email'), ' lan@example.com ');
    await tester.enterText(field('Mật khẩu'), 'matkhau123');
    await _tapButton(tester, 'Đăng nhập');
    await tester.pumpAndSettle();
    expect(sent!['password'], 'matkhau123');
    expect(find.text('Chưa có danh sách nào'), findsOneWidget);
    expect(store.token, 'moi');
  });

  testWidgets('đăng nhập: ô trống không gọi máy chủ; sai thì báo dưới ô, gõ lại là hết báo', (tester) async {
    usePhone(tester);
    final server = FakeServer()..on['POST /auth/login'] = (_) => errorResponse(401, 'bad_login', 'Email hoặc mật khẩu chưa đúng', field: 'password');
    await openApp(tester, server: server, signedIn: false);
    await _tapButton(tester, 'Đăng nhập');
    await tester.pumpAndSettle();
    expect(find.text('Nhập mật khẩu'), findsOneWidget);
    expect(server.calls, isEmpty);
    await tester.enterText(field('Email'), 'lan@example.com');
    await tester.enterText(field('Mật khẩu'), 'sai');
    await _tapButton(tester, 'Đăng nhập');
    await tester.pumpAndSettle();
    expect(find.text('Email hoặc mật khẩu chưa đúng'), findsOneWidget);
    await tester.enterText(field('Mật khẩu'), 'sai1');
    await tester.pump();
    expect(find.text('Email hoặc mật khẩu chưa đúng'), findsNothing);
  });

  testWidgets('mật khẩu bị ẩn cho tới khi bấm Hiện (NFR-01)', (tester) async {
    usePhone(tester);
    await openApp(tester, signedIn: false);
    bool hidden() => tester.widget<TextField>(field('Mật khẩu')).obscureText;
    expect(hidden(), isTrue);
    await tester.tap(find.text('Hiện'));
    await tester.pump();
    expect(hidden(), isFalse);
    await tester.tap(find.text('Ẩn'));
    await tester.pump();
    expect(hidden(), isTrue);
  });

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('chữ Hiện không đè lên ô mật khẩu, chữ x$scale', (tester) async {
      usePhone(tester, textScale: scale);
      await openApp(tester, signedIn: false);
      expect(tester.getRect(find.text('Hiện')).bottom, lessThanOrEqualTo(tester.getRect(field('Mật khẩu')).top + 1));
    });
  }

  testWidgets('bấm Đăng nhập hai lần liền chỉ gửi một lần; mất mạng thì báo và bấm lại được', (tester) async {
    usePhone(tester);
    final server = FakeServer();
    final slow = Completer<http.Response>();
    server.on['POST /auth/login'] = (_) => slow.future;
    await openApp(tester, server: server, signedIn: false);
    await tester.enterText(field('Email'), 'lan@example.com');
    await tester.enterText(field('Mật khẩu'), 'matkhau123');
    await _tapButton(tester, 'Đăng nhập');
    await tester.tap(find.byType(PrimaryButton), warnIfMissed: false);
    await tester.pump();
    await tester.tap(find.byType(PrimaryButton), warnIfMissed: false);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(server.count('POST /auth/login'), 1);
    slow.completeError(Exception('mất mạng'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Không kết nối được'), findsOneWidget);
    server.on['POST /auth/login'] = (_) => _token;
    await _tapButton(tester, 'Đăng nhập');
    await tester.pumpAndSettle();
    expect(find.text('Chưa có danh sách nào'), findsOneWidget);
  });

  testWidgets('đăng ký, gõ mã, vào màn Vào gia đình; nút quay lại không về màn đăng ký', (tester) async {
    usePhone(tester);
    final server = FakeServer(me: snapshot());
    Map<String, dynamic>? verify;
    server.on['POST /auth/register'] = (_) => jsonResponse({'data': {'email': 'minh@example.com', 'resendIn': 60}}, 201);
    server.on['POST /auth/verify'] = (b) {
      verify = b;
      return b['code'] == '123456' ? _token : errorResponse(400, 'bad_code', 'Mã chưa đúng hoặc đã hết hạn.', field: 'code');
    };
    await openApp(tester, server: server, signedIn: false);
    await _tap(tester, find.text('Đăng ký'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Tên của bạn'), 'Minh');
    await tester.enterText(field('Email'), 'minh@example.com');
    await tester.enterText(field('Mật khẩu'), 'matkhau123');
    await _tapButton(tester, 'Đăng ký');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('minh@example.com', findRichText: true), findsWidgets);
    expect(find.textContaining('Gửi lại mã sau'), findsOneWidget);

    await tester.enterText(field('Mã 6 số'), '99a9 9992');
    expect(find.text('999999'), findsOneWidget, reason: 'chỉ nhận 6 chữ số');
    await _tapButton(tester, 'Xác minh');
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Mã chưa đúng'), findsOneWidget);
    await tester.enterText(field('Mã 6 số'), '123456');
    await _tapButton(tester, 'Xác minh');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(verify, {'email': 'minh@example.com', 'password': 'matkhau123', 'code': '123456'});
    expect(find.text('Hoặc tạo gia đình mới'), findsOneWidget);
    expect(tester.state<NavigatorState>(find.byType(Navigator)).canPop(), isFalse);
  });

  testWidgets('đăng nhập khi chưa xác minh thì mở màn nhập mã', (tester) async {
    usePhone(tester);
    final server = FakeServer()..on['POST /auth/login'] = (_) => errorResponse(403, 'unverified', 'Bạn cần xác minh email trước');
    await openApp(tester, server: server, signedIn: false);
    await tester.enterText(field('Email'), 'lan@example.com');
    await tester.enterText(field('Mật khẩu'), 'matkhau123');
    await _tapButton(tester, 'Đăng nhập');
    await tester.pumpAndSettle();
    expect(find.text('Xác minh email'), findsOneWidget);
  });

  testWidgets('quên mật khẩu: gửi lại mã, đổi xong quay về đăng nhập', (tester) async {
    usePhone(tester);
    final server = FakeServer()..on['POST /auth/resend'] = (_) => jsonResponse({'data': {'resendIn': 0}});
    await openApp(tester, server: server, signedIn: false);
    await tester.enterText(field('Email'), 'lan@example.com');
    await _tap(tester, find.text('Quên mật khẩu?'));
    await tester.pumpAndSettle();
    expect(find.text('lan@example.com'), findsWidgets, reason: 'điền sẵn email đã gõ');
    await _tapButton(tester, 'Gửi mã');
    await tester.pumpAndSettle();
    server.on['POST /auth/resend'] = (_) => errorResponse(429, 'too_many', 'Bạn đợi 40 giây rồi gửi lại mã nhé');
    await _tap(tester, find.text('Gửi lại mã'));
    await tester.pumpAndSettle();
    expect(find.textContaining('đợi 40 giây'), findsOneWidget);
    await tester.enterText(field('Mã 6 số'), '123456');
    await tester.enterText(field('Mật khẩu mới'), '1234567');
    await _tapButton(tester, 'Đổi mật khẩu');
    await tester.pumpAndSettle();
    expect(find.text('Mật khẩu cần ít nhất 8 ký tự'), findsOneWidget);
    await tester.enterText(field('Mật khẩu mới'), 'matkhaumoi');
    await _tapButton(tester, 'Đổi mật khẩu');
    await tester.pumpAndSettle();
    expect(find.text('Biết nhà còn gì, cần mua gì'), findsOneWidget);
    expect(find.text('Đã đổi mật khẩu. Đăng nhập lại nhé.'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse, reason: 'bàn phím không được bật lên che lời báo');
  });

  testWidgets('nhận lời mời thì vào nhà; từ chối thì lời mời biến mất', (tester) async {
    usePhone(tester);
    final server = FakeServer(me: snapshot(invites: [inviteFromMinh]));
    server.on['POST /invites/5/decline'] = (_) => jsonResponse({'data': snapshot()});
    await openApp(tester, server: server);
    await tester.tap(find.text('Từ chối'));
    await tester.pumpAndSettle();
    expect(find.text('Vào gia đình này'), findsNothing);
    expect(find.textContaining('Nhờ họ mời lan@example.com'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    server
      ..me = snapshot(invites: [inviteFromMinh])
      ..on['POST /invites/5/accept'] = (_) => jsonResponse({'data': snapshot(household: householdJson(name: 'Nhà Minh', isOwner: false))});
    await openApp(tester, server: server);
    await tester.tap(find.text('Vào gia đình này'));
    await tester.pumpAndSettle();
    expect(find.text('Bạn đã vào gia đình Nhà Minh'), findsOneWidget);
    expect(find.text('Chưa có danh sách nào'), findsOneWidget);
  });

  testWidgets('tạo gia đình: thiếu tên thì nhắc, có tên thì vào app', (tester) async {
    usePhone(tester);
    final server = FakeServer(me: snapshot())..on['POST /household'] = (b) => jsonResponse({'data': snapshot(household: householdJson(name: b['name'] as String))}, 201);
    await openApp(tester, server: server);
    await _tap(tester, find.text('Tạo gia đình'));
    await tester.pumpAndSettle();
    expect(find.text('Đặt tên cho gia đình'), findsOneWidget);
    await tester.enterText(field('Tên gia đình'), 'Nhà mới');
    await _tap(tester, find.text('Tạo gia đình'));
    await tester.pumpAndSettle();
    expect(find.text('Đã tạo gia đình Nhà mới'), findsOneWidget);
  });

  testWidgets('chủ hộ: mời, hủy lời mời, xóa thành viên có hỏi lại', (tester) async {
    usePhone(tester);
    final server = FakeServer();
    await openApp(tester, server: server);
    await openTab(tester, 'Gia đình');
    await tester.tap(find.text('Mời thành viên'));
    await tester.pumpAndSettle();
    server.on['POST /household/invites'] = (_) => errorResponse(409, 'already_member', 'Người này đã ở trong gia đình', field: 'email');
    await tester.enterText(field('Email người được mời'), 'nguoi2@example.com');
    await tester.tap(find.text('Gửi lời mời'));
    await tester.pumpAndSettle();
    expect(find.text('Người này đã ở trong gia đình'), findsOneWidget);
    server.on['POST /household/invites'] = (b) => jsonResponse({'data': snapshot(household: householdJson(pending: [{'id': 10, 'email': b['email']}]))}, 201);
    await tester.enterText(field('Email người được mời'), 'moi@example.com');
    await tester.tap(find.text('Gửi lời mời'));
    await tester.pumpAndSettle();
    expect(find.text('moi@example.com'), findsOneWidget);
    expect(find.text('Đã gửi lời mời'), findsOneWidget);

    server.on['DELETE /household/invites/10'] = (_) => jsonResponse({'data': snapshot(household: householdJson(pending: []))});
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(find.text('moi@example.com'), findsNothing);

    server.on['DELETE /household/members/2'] = (_) => jsonResponse({'data': snapshot(household: householdJson(members: [member(1, 'Lan', isOwner: true)], pending: []))});
    await tester.tap(find.byTooltip('Xóa Minh khỏi gia đình'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Giữ lại'));
    await tester.pumpAndSettle();
    expect(server.count('DELETE /household/members/2'), 0);
    await tester.tap(find.byTooltip('Xóa Minh khỏi gia đình'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa thành viên'));
    await tester.pumpAndSettle();
    expect(find.text('Minh'), findsNothing);
  });

  testWidgets('thành viên thường không thấy nút mời, xóa, hủy; quản trị viên mới thấy Danh mục', (tester) async {
    usePhone(tester);
    final server = FakeServer(me: snapshot(household: householdJson(isOwner: false)));
    await openApp(tester, server: server);
    await openTab(tester, 'Gia đình');
    expect(find.text('Minh'), findsOneWidget);
    for (final text in ['Mời thành viên', 'Hủy', 'Danh mục thực phẩm']) {
      expect(find.text(text), findsNothing);
    }
    expect(find.byTooltip('Xóa Minh khỏi gia đình'), findsNothing);
    server.me = snapshot(isAdmin: true, household: householdJson());
    await openTab(tester, 'Đi chợ');
    await openTab(tester, 'Gia đình');
    await tester.scrollUntilVisible(find.text('Danh mục thực phẩm'), 100, scrollable: find.byType(Scrollable).hitTestable().last);
  });

  testWidgets('đang mở bảng mời mà bị mất gia đình: bảng đóng, về màn Vào gia đình', (tester) async {
    usePhone(tester);
    final server = FakeServer();
    final session = await openApp(tester, server: server);
    await openTab(tester, 'Gia đình');
    await tester.tap(find.text('Mời thành viên'));
    await tester.pumpAndSettle();
    server.me = snapshot();
    await session.refreshQuietly();
    await tester.pumpAndSettle();
    expect(find.text('Gửi lời mời'), findsNothing);
    expect(find.text('Vào gia đình'), findsOneWidget);
    expect(find.text('Bạn không còn trong gia đình Nhà mình'), findsOneWidget);
  });

  testWidgets('đăng xuất hỏi lại rồi về màn đăng nhập', (tester) async {
    usePhone(tester);
    final store = MemoryTokenStore('the');
    await openApp(tester, store: store);
    await openTab(tester, 'Gia đình');
    await tester.tap(find.text('Đăng xuất'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PrimaryButton, 'Đăng xuất'));
    await tester.pumpAndSettle();
    expect(find.text('Quên mật khẩu?'), findsOneWidget);
    expect(store.token, isNull);
  });

  for (final (width, height, scale, keyboard) in [(320.0, 568.0, 1.0, 250.0), (320.0, 568.0, 2.0, 0.0), (320.0, 640.0, 1.3, 260.0), (412.0, 915.0, 2.0, 300.0)]) {
    testWidgets('không tràn, nút chính nằm trên bàn phím: ${width.toInt()}x${height.toInt()}, chữ x$scale', (tester) async {
      usePhone(tester, width: width, height: height, textScale: scale);
      final server = FakeServer()
        ..on['POST /auth/resend'] = ((_) => jsonResponse({'data': {'resendIn': 0}}))
        ..on['POST /auth/login'] = (_) => errorResponse(403, 'unverified', 'x');
      await openApp(tester, server: server, signedIn: false);
      await expectTouchTargets(tester);
      Future<void> check(String button) async {
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 2);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tester.getRect(find.widgetWithText(PrimaryButton, button)).bottom, lessThanOrEqualTo(height - keyboard));
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpAndSettle();
        await expectTouchTargets(tester);
      }

      Future<void> back() async {
        await tester.tap(find.byTooltip('Quay lại'));
        await tester.pumpAndSettle();
      }

      await _tap(tester, find.text('Đăng ký'));
      await tester.pumpAndSettle();
      await _tapButton(tester, 'Đăng ký'); // hiện đủ ba dòng lỗi
      await check('Đăng ký');
      await back();
      await tester.enterText(field('Email'), 'lan@example.com');
      await tester.enterText(field('Mật khẩu'), 'matkhau123');
      await _tapButton(tester, 'Đăng nhập');
      await tester.pumpAndSettle();
      await check('Xác minh');
      await back();
      await _tap(tester, find.text('Quên mật khẩu?'));
      await tester.pumpAndSettle();
      await check('Gửi mã');
      await _tapButton(tester, 'Gửi mã');
      await tester.pumpAndSettle();
      await check('Đổi mật khẩu');

      await tester.pumpWidget(const SizedBox());
      await openApp(tester, server: FakeServer(me: snapshot(invites: [inviteFromMinh])));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectTouchTargets(tester);
    });
  }
}
