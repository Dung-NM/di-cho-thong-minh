import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Nơi giữ phiên đăng nhập giữa các lần mở app.
abstract interface class TokenStore {
  Future<String?> read();
  Future<void> write(String? token);
}

/// Mã hóa bằng khóa của Android nên app khác không đọc được.
class SecureTokenStore implements TokenStore {
  static const _key = 'session';
  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } on PlatformException {
      return null; // khóa của máy đã đổi: coi như chưa đăng nhập, đăng nhập lại là xong
    }
  }

  @override
  Future<void> write(String? token) => token == null ? _storage.delete(key: _key) : _storage.write(key: _key, value: token);
}
