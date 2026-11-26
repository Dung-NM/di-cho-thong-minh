import 'package:web/web.dart';

import 'local_store.dart';

LocalStore deviceStore() => const BrowserLocalStore();

/// Bản web: giữ trong bộ nhớ của trình duyệt, chỉ trang này đọc được.
class BrowserLocalStore implements LocalStore {
  const BrowserLocalStore();

  static String _key(String name) => 'di-cho-$name';

  @override
  Future<String?> read(String name) async => window.localStorage.getItem(_key(name));

  @override
  Future<void> write(String name, String? text) async =>
      text == null ? window.localStorage.removeItem(_key(name)) : window.localStorage.setItem(_key(name), text);
}
