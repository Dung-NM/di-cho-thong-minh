export 'local_store_file.dart' if (dart.library.js_interop) 'local_store_web.dart' show deviceStore;

/// Chỗ giữ dữ liệu trên máy để mở app lúc không có mạng, và các việc còn chờ gửi.
abstract interface class LocalStore {
  Future<String?> read(String name);

  /// [text] null là xóa.
  Future<void> write(String name, String? text);
}

/// Tên các phần đang giữ.
abstract final class Saved {
  static const me = 'me', home = 'home', marks = 'marks';
  static const all = [me, home, marks];
}
