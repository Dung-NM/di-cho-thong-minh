import 'dart:async';

import 'package:di_cho_thong_minh/data/local_store.dart';
import 'package:di_cho_thong_minh/features/shopping/list_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'shop_server.dart';
import 'support.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('vào app thì gửi mã thiết bị, kể cả khi chưa ở nhà nào; đăng xuất thì thôi nhận', (tester) async {
    usePhone(tester);
    final push = FakePush(), server = FakeServer(me: snapshot());
    final session = await openApp(tester, server: server, push: push);
    expect(push.calls, ['turnOn']);
    expect(server.count('POST /me/device'), 1);
    await session.logout();
    await tester.pumpAndSettle();
    expect(push.calls, ['turnOn', 'turnOff']);
  });

  testWidgets('bấm thông báo lúc app đang tắt: mở thẳng danh sách', (tester) async {
    usePhone(tester);
    await openApp(tester, server: ShopServer(), push: FakePush(tapped: 1));
    await tester.pumpAndSettle();
    expect(tester.widget<ListPage>(find.byType(ListPage)).listId, 1);
  });

  testWidgets('app tắt hẳn rồi mở lại bằng dữ liệu trên máy: vẫn bật nhắc hạn, gửi mã thiết bị và mở đúng danh sách', (tester) async {
    usePhone(tester);
    final local = MemoryLocalStore();
    await openApp(tester, server: ShopServer(), local: local);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    expect(local.saved, contains(Saved.me));

    final push = FakePush(tapped: 1), reminders = FakeReminders();
    await openApp(tester, server: ShopServer(), local: local, push: push, reminders: reminders);
    await tester.pumpAndSettle();
    expect(push.calls, ['turnOn']);
    expect(reminders.calls, ['turnOn']);
    expect(tester.widget<ListPage>(find.byType(ListPage)).listId, 1);
  });

  testWidgets('bấm lúc đang xem chỗ khác: đóng màn đó; danh sách đã xóa thì chỉ về tab Đi chợ', (tester) async {
    usePhone(tester);
    final push = FakePush();
    await openApp(tester, server: ShopServer(), push: push);
    await openTab(tester, 'Gia đình');
    push.tap(1);
    await tester.pumpAndSettle();
    expect(find.byType(ListPage), findsOneWidget);
    push.tap(999);
    await tester.pumpAndSettle();
    expect(find.byType(ListPage), findsNothing);
    expect(find.text('Đi chợ cuối tuần').hitTestable(), findsOneWidget);
  });

  testWidgets('danh sách mới tạo, bấm thông báo đúng lúc app quay lại và đang tự tải', (tester) async {
    usePhone(tester);
    final push = FakePush(), server = ShopServer();
    await openApp(tester, server: server, push: push);
    await tester.pumpAndSettle();
    server.lists.add(listJson(2, 'Chợ chiều', 'draft', [shopItem(21, 10, 500, 1, to: 1)]));
    push.tap(2);
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
    expect(tester.widget<ListPage>(find.byType(ListPage)).listId, 2);
  });

  testWidgets('bấm thông báo lúc nhiều lượt tải chồng nhau: chờ lượt mới nhất rồi mở danh sách', (tester) async {
    usePhone(tester);
    final push = FakePush(), server = ShopServer();
    await openApp(tester, server: server, push: push);
    await tester.pumpAndSettle();
    server.lists.add(listJson(2, 'Chợ chiều', 'draft', [shopItem(21, 10, 500, 1, to: 1)]));
    final reply = server.on['GET /household/data']!, waiting = <Completer<void>>[];
    server.on['GET /household/data'] = (body) async {
      final turn = Completer<void>();
      waiting.add(turn);
      await turn.future;
      return reply(body);
    };
    void resume() {
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
    }

    push.tap(2);
    // Cứ lượt cũ trả lời xong thì đã có lượt khác chen vào.
    for (var i = 0; i < 3; i++) {
      resume();
      await tester.pump();
      waiting[i].complete();
      await tester.pump();
    }
    for (var i = 3; i < waiting.length; i++) {
      waiting[i].complete();
      await tester.pump();
    }
    server.on['GET /household/data'] = reply;
    await tester.pumpAndSettle();
    expect(tester.widget<ListPage>(find.byType(ListPage)).listId, 2);
  });

  testWidgets('tin tới lúc app đang mở thì hiện ở dưới; có màn che thì đợi đóng màn đó', (tester) async {
    usePhone(tester);
    final push = FakePush();
    await openApp(tester, server: ShopServer(), push: push);
    await tester.pumpAndSettle();
    push.receive('Lan giao bạn mua 2 món');
    await tester.pumpAndSettle();
    expect(find.text('Lan giao bạn mua 2 món').hitTestable(), findsOneWidget);
    push.tap(1);
    await tester.pumpAndSettle();
    push.receive('Lan giao bạn mua 3 món');
    await tester.pumpAndSettle();
    expect(find.text('Lan giao bạn mua 3 món'), findsNothing);
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();
    expect(find.text('Lan giao bạn mua 3 món').hitTestable(), findsOneWidget);
  });

  testWidgets('được giao món thì mời bật thông báo; không có Firebase thì không hứa', (tester) async {
    usePhone(tester);
    for (final on in [false, true]) {
      final server = ShopServer(lists: [listJson(1, 'Chợ', 'draft', [shopItem(11, 10, 500, 1, to: 1)])]);
      await tester.pumpWidget(const SizedBox());
      await openApp(tester, server: server, reminders: FakeReminders(allowed: false, canAsk: true), push: FakePush()..isOn = on);
      await tester.pumpAndSettle();
      expect(find.text('Báo khi bạn được giao món?'), on ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('chưa ở nhà nào: bật được báo lời mời', (tester) async {
    usePhone(tester);
    final reminders = FakeReminders(allowed: false, canAsk: true);
    await openApp(tester, server: FakeServer(me: snapshot()), reminders: reminders, push: FakePush());
    await tester.pumpAndSettle();
    await expectTouchTargets(tester);
    await tester.tap(find.text('Báo cho tôi khi có lời mời'));
    await tester.pumpAndSettle();
    expect(reminders.calls, contains('enable'));
    expect(find.text('Báo cho tôi khi có lời mời'), findsNothing);
  });
}
