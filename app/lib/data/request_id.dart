import 'dart:math';

/// Mã ngẫu nhiên cho một lần gửi.
String newRequestId() {
  final random = Random.secure();
  return [for (var i = 0; i < 24; i++) random.nextInt(16).toRadixString(16)].join();
}
