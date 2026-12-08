import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Lỗi khi gọi máy chủ. [message] đọc được ngay cho người dùng.
class ApiException implements Exception {
  const ApiException(this.message, {this.code = '', this.status = 0, this.field, this.offline = false});

  final String message;
  final String code;
  final int status;

  /// Ô nhập bị sai, nếu máy chủ chỉ ra được.
  final String? field;

  /// Không tới được máy chủ (mất mạng, máy chủ tắt, chờ quá lâu).
  final bool offline;

  @override
  String toString() => 'ApiException($status $code: $message)';
}

/// Gọi máy chủ. Thành công trả về phần `data`, còn lại ném [ApiException].
class ApiClient {
  ApiClient({http.Client? client, String? baseUrl, this.timeout = const Duration(seconds: 10)}) : _http = client ?? http.Client(), baseUrl = baseUrl ?? _defaultBaseUrl;

  /// 10.0.2.2 là địa chỉ của máy tính khi nhìn từ máy ảo Android.
  /// Đổi lúc đóng gói: flutter build apk --dart-define=API_URL=https://...
  /// Bản web do chính máy chủ đưa ra nên gọi lại đúng nơi đã mở trang.
  static final _defaultBaseUrl = _setUrl.isNotEmpty ? _setUrl : (kIsWeb ? Uri.base.origin : 'http://10.0.2.2:3000');
  static const _setUrl = String.fromEnvironment('API_URL');

  final http.Client _http;
  final String baseUrl;
  final Duration timeout;

  /// Phiên đăng nhập hiện tại, gửi kèm mọi yêu cầu.
  String? token;

  /// Gọi khi máy chủ nói phiên hiện tại không còn hiệu lực.
  void Function()? onSignedOut;

  /// [wait] là chờ lâu hơn thường lệ, khi máy chủ phải hỏi AI hoặc giữ câu hỏi lại tới lúc có thay đổi.
  Future<Object?> get(String path, {Map<String, String>? query, Duration? wait}) => _send('GET', path, query: query, wait: wait);
  Future<Object?> post(String path, [Object? body, Duration? wait]) => _send('POST', path, body: body, wait: wait);
  Future<Object?> put(String path, [Object? body]) => _send('PUT', path, body: body);
  Future<Object?> delete(String path) => _send('DELETE', path);

  Future<Object?> _send(String method, String path, {Map<String, String>? query, Object? body, Duration? wait}) async {
    final sentToken = token;
    final request = http.Request(method, Uri.parse('$baseUrl$path').replace(queryParameters: query));
    if (sentToken != null) request.headers['authorization'] = 'Bearer $sentToken';
    if (body != null) {
      request.headers['content-type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }
    final http.Response response;
    try {
      response = await _http.send(request).then(http.Response.fromStream).timeout(wait ?? timeout);
    } on TimeoutException {
      throw const ApiException('Máy chủ trả lời quá lâu. Bạn kiểm tra mạng rồi thử lại nhé.', offline: true);
    } on Exception {
      // SocketException, ClientException, lỗi TLS: đều là không tới được máy chủ.
      throw const ApiException('Không kết nối được máy chủ. Bạn kiểm tra mạng rồi thử lại nhé.', offline: true);
    }
    try {
      return _read(response);
    } on ApiException catch (e) {
      // Câu trả lời muộn của phiên cũ không được đẩy phiên mới ra ngoài.
      if (e.code == 'signed_out' && sentToken != null && sentToken == token) onSignedOut?.call();
      rethrow;
    }
  }

  Object? _read(http.Response response) {
    Object? json;
    try {
      json = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      json = null; // ví dụ trang lỗi HTML của nơi đặt máy chủ
    }
    final status = response.statusCode;
    if (json is Map && status >= 200 && status < 300) return json['data'];
    final error = json is Map && json['error'] is Map ? json['error'] as Map : const {};
    throw ApiException(
      error['message']?.toString() ?? 'Máy chủ gặp lỗi, bạn thử lại sau nhé.',
      code: error['code']?.toString() ?? '',
      status: status,
      field: error['field']?.toString(),
    );
  }

  void close() => _http.close();
}
