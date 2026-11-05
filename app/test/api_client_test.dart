import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:di_cho_thong_minh/data/api_client.dart';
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
    await expectLater(ApiClient(client: MockClient((_) async => throw const SocketException('tắt'))).get('/x'), apiError(offline: true, message: contains('Không kết nối được')));
    final slow = ApiClient(client: MockClient((_) => Completer<http.Response>().future), timeout: const Duration(milliseconds: 20));
    await expectLater(slow.get('/x'), apiError(offline: true, message: contains('quá lâu')));
  });

  test('gửi kèm phiên đăng nhập; chỉ báo hết phiên khi đúng phiên đang dùng bị từ chối', () async {
    final sent = <String?>[];
    var ended = 0;
    late ApiClient api;
    var swap = false;
    api = ApiClient(
      client: MockClient((r) async {
        sent.add(r.headers['authorization']);
        if (swap) api.token = 'moi'; // đăng nhập lại trong lúc yêu cầu cũ còn đang chạy
        return errorResponse(401, 'signed_out', 'Bạn đăng nhập lại nhé');
      }),
    )..onSignedOut = () => ended++;
    await expectLater(api.get('/me'), throwsA(isA<ApiException>()));
    expect((sent.last, ended), (null, 0));
    api.token = 'cu';
    await expectLater(api.get('/me'), throwsA(isA<ApiException>()));
    expect((sent.last, ended), ('Bearer cu', 1));
    swap = true;
    await expectLater(api.get('/me'), throwsA(isA<ApiException>()));
    expect(ended, 1);
  });
}
