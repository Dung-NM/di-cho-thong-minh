import 'dart:async';
import 'dart:convert';

import 'package:di_cho_thong_minh/data/api_client.dart';
import 'package:di_cho_thong_minh/data/server_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support.dart';

Matcher apiError({bool offline = false, int status = 0, String code = '', Object? message}) => throwsA(
  isA<ApiException>()
      .having((e) => e.offline, 'offline', offline)
      .having((e) => e.status, 'status', status)
      .having((e) => e.code, 'code', code)
      .having((e) => e.message, 'message', message ?? isNotEmpty),
);

void main() {
  test('trả về phần data và gửi tiếng Việt đúng mã', () async {
    late http.Request sent;
    final api = ApiClient(
      baseUrl: 'http://may',
      client: MockClient((r) async {
        sent = r;
        return jsonResponse({'data': {'ten': 'Rau dền'}});
      }),
    );
    expect(await api.post('/foods', {'name': 'Rau dền'}), {'ten': 'Rau dền'});
    expect(sent.method, 'POST');
    expect(jsonDecode(utf8.decode(sent.bodyBytes)), {'name': 'Rau dền'});
    await api.get('/foods', query: {'q': 'cá & tôm'});
    expect(sent.url.queryParameters, {'q': 'cá & tôm'});
  });

  test('lỗi nghiệp vụ giữ nguyên lời nhắn của máy chủ', () {
    final api = ApiClient(client: MockClient((_) async => jsonResponse({'error': {'code': 'dup', 'message': 'Tên đã có', 'field': 'name'}}, 409)));
    expect(api.get('/x'), apiError(status: 409, code: 'dup', message: 'Tên đã có'));
  });

  test('trang lỗi HTML vẫn thành lỗi đọc được, không coi là thành công', () {
    for (final status in [200, 502]) {
      final api = ApiClient(client: MockClient((_) async => http.Response('<html>', status)));
      expect(api.get('/x'), apiError(status: status, message: contains('Máy chủ gặp lỗi')));
    }
  });

  test('mất mạng và chờ quá lâu đều là offline', () async {
    await expectLater(offlineApi().get('/x'), apiError(offline: true, message: contains('Không kết nối được')));
    final slow = ApiClient(client: MockClient((_) => Completer<http.Response>().future), timeout: const Duration(milliseconds: 20));
    await expectLater(slow.get('/x'), apiError(offline: true, message: contains('quá lâu')));
  });

  test('bấm thử lại liên tiếp chỉ gọi máy chủ một lần', () async {
    var calls = 0;
    final status = ServerStatus(ApiClient(client: MockClient((_) async {
      calls++;
      return jsonResponse({'data': {}});
    })));
    await Future.wait([status.check(), status.check(), status.check()]);
    expect(calls, 1);
    expect(status.state, ServerState.ready);
    await status.check();
    expect(calls, 2);
  });
}
