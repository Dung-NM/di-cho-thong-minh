import 'dart:async';

import 'package:di_cho_thong_minh/data/api_client.dart';
import 'package:di_cho_thong_minh/data/session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'support.dart';

void main() {
  test('mở lại app: có phiên thì vào thẳng, không có thì về đăng nhập', () async {
    final a = Session(FakeServer().api, MemoryTokenStore('the'), MemoryLocalStore());
    await a.start();
    expect(a.stage, Stage.ready);
    final server = FakeServer();
    final b = Session(server.api, MemoryTokenStore(), MemoryLocalStore());
    await b.start();
    expect(b.stage, Stage.signedOut);
    expect(server.calls, isEmpty);
  });

  test('phiên hết hạn: về đăng nhập, xóa phiên đã lưu, có lời báo', () async {
    final server = FakeServer()..on['GET /me'] = (_) => errorResponse(401, 'signed_out', 'Bạn đăng nhập lại nhé');
    final store = MemoryTokenStore('cu');
    final s = Session(server.api, store, MemoryLocalStore());
    await s.start();
    expect(s.stage, Stage.signedOut);
    expect(store.token, isNull);
    expect(s.takeNotice(), contains('Phiên đăng nhập đã hết'));
    expect(s.takeNotice(), isNull);
  });

  test('mất mạng lúc mở app thì giữ nguyên phiên', () async {
    final server = FakeServer()..offline = true;
    final store = MemoryTokenStore('the');
    final s = Session(server.api, store, MemoryLocalStore());
    await s.start();
    expect(s.stage, Stage.offline);
    expect(store.token, 'the');
    server.offline = false;
    await s.retry();
    expect(s.stage, Stage.ready);
  });

  test('đang dùng mà mất mạng thì không bị đẩy ra màn lỗi', () async {
    final server = FakeServer();
    final s = Session(server.api, MemoryTokenStore('the'), MemoryLocalStore());
    await s.start();
    server.offline = true;
    await s.refreshQuietly();
    expect(s.stage, Stage.ready);
  });

  test('bị xóa khỏi gia đình: lần làm mới sau chuyển về màn Vào gia đình kèm lời báo', () async {
    final server = FakeServer();
    final s = Session(server.api, MemoryTokenStore('the'), MemoryLocalStore());
    await s.start();
    server.me = snapshot();
    await s.refreshQuietly();
    expect(s.stage, Stage.noHousehold);
    expect(s.takeNotice(), 'Bạn không còn trong gia đình Nhà mình');
  });

  test('câu trả lời cũ về muộn không đè lên câu trả lời mới', () async {
    final server = FakeServer(me: snapshot());
    final s = Session(server.api, MemoryTokenStore('the'), MemoryLocalStore());
    await s.start();
    final slow = Completer<http.Response>();
    server.on['GET /me'] = (_) => slow.future;
    server.on['POST /household'] = (_) => jsonResponse({'data': snapshot(household: householdJson())}, 201);
    final old = s.refresh();
    await s.createHousehold('Nhà mình');
    slow.complete(jsonResponse({'data': snapshot()}));
    await old;
    expect(s.stage, Stage.ready);
  });

  test('đăng xuất ngay cả khi mất mạng; câu trả lời đang về sau đó bị bỏ qua', () async {
    final server = FakeServer();
    final store = MemoryTokenStore('the');
    final s = Session(server.api, store, MemoryLocalStore());
    await s.start();
    final slow = Completer<http.Response>();
    server.on['GET /me'] = (_) => slow.future;
    final old = s.refresh();
    await pumpEventQueue(); // yêu cầu đã tới máy chủ rồi mới mất mạng
    server.offline = true;
    await s.logout();
    expect((s.stage, store.token), (Stage.signedOut, null));
    slow.complete(jsonResponse({'data': snapshot(household: householdJson())}));
    await old;
    expect(s.stage, Stage.signedOut);
  });

  test('lời mời vừa bị hủy: báo lỗi và tự lấy lại danh sách', () async {
    final server = FakeServer(me: snapshot(invites: [inviteFromMinh]));
    final s = Session(server.api, MemoryTokenStore('the'), MemoryLocalStore());
    await s.start();
    server
      ..me = snapshot()
      ..on['POST /invites/5/accept'] = (_) => errorResponse(404, 'invite_gone', 'Lời mời này không còn nữa');
    await expectLater(s.acceptInvite(s.invites.single), throwsA(isA<ApiException>()));
    await pumpEventQueue();
    expect(s.invites, isEmpty);
  });
}
