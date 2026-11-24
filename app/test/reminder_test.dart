import 'dart:convert';
import 'dart:io';

import 'package:di_cho_thong_minh/data/dates.dart';
import 'package:di_cho_thong_minh/data/local_store.dart';
import 'package:di_cho_thong_minh/data/reminder.dart';
import 'package:di_cho_thong_minh/ui/inputs.dart';
import 'package:di_cho_thong_minh/ui/panels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

class _Inbox implements ReminderChannel {
  final got = <Reminder>[];

  @override
  Future<void> send(Reminder reminder) async => got.add(reminder);
}

class _Broken implements ReminderChannel {
  @override
  Future<void> send(Reminder reminder) async => throw StateError('kênh hỏng');
}

final _cases = (jsonDecode(File('../backend/test/reminder_cases.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();

/// Dữ liệu giữ trên máy sau lần mở app gần nhất.
MemoryLocalStore _phone({List<Map<String, dynamic>>? items, String owner = '1-1', Map<String, dynamic>? me}) => MemoryLocalStore()
  ..saved[Saved.me] = jsonEncode(me ?? snapshot(household: householdJson()))
  ..saved[Saved.home] = jsonEncode({'owner': owner, 'data': fridgeJson(items: items ?? fullFridge())});

Future<List<Reminder>> _ring(FakeServer server, {LocalStore? local, String? token = 'the', List<ReminderChannel> before = const []}) async {
  final inbox = _Inbox();
  await runReminder(api: server.api, tokens: MemoryTokenStore(token), local: local ?? MemoryLocalStore(), channels: [...before, inbox], now: () => kToday);
  return inbox.got;
}

const _fromServer = (title: '2 món sắp hết hạn', body: 'Sữa hết hạn hôm nay. Rau còn 1 ngày.');
FakeServer _answering(Reminder? r) => FakeServer()..on['POST /household/reminder'] = (_) => jsonResponse({'data': {'reminder': r == null ? null : {'title': r.title, 'body': r.body}}});

/// Tên các món đang hiện trong tủ.
List<String> _names(WidgetTester t) => [for (final r in t.widgetList<ListRow>(find.byType(ListRow).hitTestable())) r.title];
const _expiring = ['Sữa tươi không đường', 'Thịt bò thăn', 'Thịt gà ta'];

void main() {
  setUpAll(loadFonts);

  // NFR-08: mọi ví dụ chạy hai lần, một mình và cùng với một kênh mới (bị hỏng).
  for (final extra in [<ReminderChannel>[], <ReminderChannel>[_Broken()]]) {
    group(extra.isEmpty ? 'lời nhắc lúc mất mạng' : 'thêm một kênh mới, kênh đó hỏng', () {
      for (final c in _cases) {
        test(c['name'] as String, () async {
          final catalog = catalogJson();
          final foods = catalog['foods'] as List;
          final items = <Map<String, dynamic>>[];
          for (final (i, line) in (c['items'] as List).cast<List<dynamic>>().indexed) {
            foods.add({...(foods.first as Map<String, dynamic>), 'id': 100 + i, 'name': line[0]});
            items.add(itemJson(i + 1, 100 + i, 1, 1, left: line[1] as int?));
          }
          final me = snapshot(household: householdJson()..['warnDays'] = c['warnDays']);
          final local = _phone(me: me)..saved[Saved.home] = jsonEncode({'owner': '1-1', 'data': fridgeJson(items: items, catalog: catalog)});
          final got = await _ring(FakeServer()..offline = true, local: local, before: extra);
          expect(got, [if (c['title'] != null) (title: c['title'] as String, body: c['body'] as String)]);
        });
      }
    });
  }

  group('tới giờ nhắc', () {
    test('có mạng thì theo máy chủ, không theo dữ liệu cũ trên máy', () async {
      expect(await _ring(_answering(_fromServer), local: _phone()), [_fromServer]);
      // Người nhà vừa dùng hết, hoặc điện thoại kia của mình đã nhắc.
      expect(await _ring(_answering(null), local: _phone()), isEmpty);
    });

    test('máy chủ lỗi thì tính trên máy; bị từ chối thì không nhắc', () async {
      FakeServer failing(int status, String code) => FakeServer()..on['POST /household/reminder'] = (_) => errorResponse(status, code, 'lỗi');
      expect(await _ring(failing(500, 'server'), local: _phone()), hasLength(1));
      expect(await _ring(failing(401, 'signed_out'), local: _phone()), isEmpty);
      expect(await _ring(failing(403, 'no_household'), local: _phone()), isEmpty);
    });

    test('đã đăng xuất, chưa có dữ liệu, dữ liệu hỏng hoặc của nhà khác thì không nhắc', () async {
      final server = _answering(_fromServer);
      expect(await _ring(server, token: null), isEmpty);
      expect(server.calls, isEmpty);
      final off = FakeServer()..offline = true;
      expect(await _ring(off), isEmpty);
      expect(await _ring(off, local: _phone(owner: '1-2')), isEmpty);
      expect(await _ring(off, local: _phone(me: snapshot())), isEmpty);
      expect(await _ring(off, local: _phone()..saved[Saved.home] = '{hỏng'), isEmpty);
    });

    test('chạy nền không sửa gì trên máy', () async {
      final local = _phone();
      final before = {...local.saved};
      await _ring(FakeServer()..offline = true, local: local);
      expect(local.saved, before);
    });
  });

  group('bấm thông báo', () {
    testWidgets('app đang tắt: mở thẳng các món sắp hết hạn, rồi xem được cả tủ', (tester) async {
      usePhone(tester, height: 1100);
      final reminders = FakeReminders(fromNotification: true);
      await openApp(tester, server: fridgeServer(), reminders: reminders);
      await tester.pumpAndSettle();
      expect(_names(tester), _expiring);
      expect(find.textContaining('Đây là các món sắp hết hạn'), findsOneWidget);
      await expectTouchTargets(tester);
      await tester.tap(find.text('Xem cả tủ'));
      await tester.pumpAndSettle();
      expect(_names(tester), hasLength(7));
      expect(find.textContaining('Đây là các món sắp hết hạn'), findsNothing);
    });

    testWidgets('app đang chạy: đóng màn đang xem, bỏ chữ đang tìm', (tester) async {
      usePhone(tester, height: 1100);
      final reminders = FakeReminders();
      await openApp(tester, server: fridgeServer(), reminders: reminders);
      await openTab(tester, 'Tủ lạnh');
      await tester.enterText(find.descendant(of: find.byType(SearchField).hitTestable(), matching: find.byType(TextField)), 'hanh');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hành tây'));
      await tester.pumpAndSettle();
      reminders.tapNotification();
      await tester.pumpAndSettle();
      expect(_names(tester), _expiring);
    });

    testWidgets('app mở từ hôm trước thì tính lại theo hôm nay', (tester) async {
      usePhone(tester, height: 1100);
      var now = kToday;
      final reminders = FakeReminders();
      await openApp(tester, server: fridgeServer(), reminders: reminders, now: () => now);
      now = kToday.add(const Duration(days: 1));
      reminders.tapNotification();
      await tester.pumpAndSettle();
      expect(_names(tester), ['Thịt bò thăn', 'Thịt gà ta', 'Trứng gà']);
    });

    testWidgets('đang có thay đổi chưa lưu thì giữ nguyên màn đó, đóng xong mới tới tủ', (tester) async {
      usePhone(tester, height: 1100);
      final reminders = FakeReminders();
      await openApp(tester, server: fridgeServer(), reminders: reminders);
      await openTab(tester, 'Tủ lạnh');
      await tester.tap(find.text('Cất đồ vào tủ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trứng gà').hitTestable().first);
      await tester.pumpAndSettle();
      reminders.tapNotification();
      await tester.pumpAndSettle();
      expect(find.text('Cất 1 món vào tủ'), findsOneWidget);
    });

    testWidgets('FR-09: lùi hạn 2 ngày, số lượng giữ nguyên', (tester) async {
      usePhone(tester, height: 1100);
      final sent = <Map<String, dynamic>>[];
      await openApp(tester, server: fridgeServer(sent: sent), reminders: FakeReminders(fromNotification: true));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thịt bò thăn'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 2; i++) {
        await tapVisible(tester, find.byTooltip('Muộn hơn một ngày'));
      }
      await tapVisible(tester, find.text('Lưu'));
      expect(sent.single['expiresOn'], formatDay(addDays(kToday, 4)));
      expect(sent.single['quantity'], 200);
    });

    testWidgets('xử lý hết rồi thì nói rõ là không còn món nào', (tester) async {
      usePhone(tester);
      await openApp(tester, server: fridgeServer(fridge: fridgeJson(items: [itemJson(1, 7, 6, 5, left: 9)])), reminders: FakeReminders(fromNotification: true));
      await tester.pumpAndSettle();
      expect(find.text('Không còn món nào sắp hết hạn'), findsOneWidget);
      await tester.tap(find.text('Xem cả tủ'));
      await tester.pumpAndSettle();
      expect(_names(tester), ['Trứng gà']);
    });
  });

  group('quyền hiện thông báo', () {
    testWidgets('mời một lần khi tủ có món có hạn; đồng ý thì Android mới hỏi', (tester) async {
      usePhone(tester);
      final reminders = FakeReminders(allowed: false, canAsk: true);
      await openApp(tester, server: fridgeServer(), reminders: reminders);
      await tester.pumpAndSettle();
      expect(find.text('Nhắc khi đồ sắp hết hạn?'), findsOneWidget);
      expect(reminders.calls, isNot(contains('enable')));
      await expectTouchTargets(tester);
      await tester.tap(find.text('Bật thông báo'));
      await tester.pumpAndSettle();
      expect(reminders.calls, ['turnOn', 'enable']);
      await openTab(tester, 'Gia đình');
      expect(find.text('Điện thoại đang tắt thông báo'), findsNothing);
    });

    testWidgets('không cần thì thôi hỏi, bật lại được ở tab Gia đình', (tester) async {
      usePhone(tester);
      final reminders = FakeReminders(allowed: false, canAsk: true);
      await openApp(tester, server: fridgeServer(household: householdJson(isOwner: false)), reminders: reminders);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Không cần'));
      await tester.pumpAndSettle();
      await openTab(tester, 'Tủ lạnh');
      expect(find.text('Nhắc khi đồ sắp hết hạn?'), findsNothing);
      await openTab(tester, 'Gia đình');
      expect(find.text('Điện thoại đang tắt thông báo'), findsOneWidget);
      await tester.tap(find.text('Bật'));
      await tester.pumpAndSettle();
      expect(reminders.calls.last, 'enable');
      expect(find.text('Điện thoại đang tắt thông báo'), findsNothing);
    });

    testWidgets('tủ chưa có món có hạn thì chưa hỏi; cất xong, về lại tủ mới hỏi', (tester) async {
      usePhone(tester);
      final server = fridgeServer(fridge: fridgeJson(items: [itemJson(1, 9, 3, 6)]));
      server.on['POST /household/fridge'] = (_) => jsonResponse({'data': fridgeJson(items: fullFridge())});
      await openApp(tester, server: server, reminders: FakeReminders(allowed: false, canAsk: true));
      await openTab(tester, 'Tủ lạnh');
      expect(find.text('Nhắc khi đồ sắp hết hạn?'), findsNothing);
      await tester.tap(find.text('Cất đồ vào tủ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trứng gà').hitTestable().first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cất 1 món vào tủ'));
      await tester.pumpAndSettle();
      expect(find.text('Nhắc khi đồ sắp hết hạn?'), findsOneWidget);
      expect(find.text('Cất 1 món vào tủ'), findsNothing);
    });

    testWidgets('bật lại trong cài đặt của máy rồi quay về app thì dòng báo biến mất', (tester) async {
      usePhone(tester);
      final reminders = FakeReminders(allowed: false, offered: true);
      await openApp(tester, reminders: reminders);
      await openTab(tester, 'Gia đình');
      expect(find.text('Điện thoại đang tắt thông báo'), findsOneWidget);
      reminders.allowed = true;
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pumpAndSettle();
      expect(find.text('Điện thoại đang tắt thông báo'), findsNothing);
    });
  });

  group('khi nào nhắc', () {
    testWidgets('vào nhà thì bật, đăng xuất thì tắt', (tester) async {
      usePhone(tester);
      final reminders = FakeReminders();
      final session = await openApp(tester, reminders: reminders);
      expect(reminders.calls, ['turnOn']);
      await session.logout();
      await tester.pumpAndSettle();
      expect(reminders.calls, ['turnOn', 'turnOff']);
    });

    testWidgets('bị xóa khỏi gia đình thì tắt', (tester) async {
      usePhone(tester);
      final reminders = FakeReminders(), server = FakeServer();
      final session = await openApp(tester, server: server, reminders: reminders);
      server.me = snapshot();
      await session.refreshQuietly();
      await tester.pumpAndSettle();
      expect(reminders.calls, ['turnOn', 'turnOff']);
    });
  });
}
