import 'dart:math';

/// Mã ngẫu nhiên cho một lần gửi.
String newRequestId() {
  final random = Random.secure();
  return [for (var i = 0; i < 24; i++) random.nextInt(16).toRadixString(16)].join();
}

/// Mã của lần gửi trong một biểu mẫu: gửi lại cùng nội dung thì cùng một mã, đổi nội dung thì mã mới.
class RequestKey {
  Object? _what;
  String _id = '';

  /// [what] so bằng `==`, nên dùng record hoặc chuỗi.
  String of(Object what) {
    if (what != _what) {
      _what = what;
      _id = newRequestId();
    }
    return _id;
  }
}
