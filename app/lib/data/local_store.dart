import 'dart:io';

import 'package:path_provider/path_provider.dart';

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

/// Mỗi phần một tệp trong thư mục riêng của app, app khác không đọc được.
class FileLocalStore implements LocalStore {
  late final Future<Directory> _dir = getApplicationSupportDirectory();

  /// Đọc và ghi lần lượt, để lần ghi sau luôn là lần còn lại.
  Future<void> _lane = Future.value();

  Future<T> _inTurn<T>(Future<T> Function() run) {
    final result = _lane.then((_) => run());
    _lane = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<File> _file(String name) async => File('${(await _dir).path}/$name.json');

  @override
  Future<String?> read(String name) => _inTurn(() async {
    final file = await _file(name);
    return await file.exists() ? file.readAsString() : null;
  });

  /// Ghi ra tệp tạm rồi mới đổi tên: tắt máy giữa chừng thì bản cũ vẫn nguyên.
  @override
  Future<void> write(String name, String? text) => _inTurn(() async {
    final file = await _file(name);
    if (text == null) {
      if (await file.exists()) await file.delete();
      return;
    }
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(text, flush: true);
    await temp.rename(file.path);
  });
}
