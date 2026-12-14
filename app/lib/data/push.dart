import 'dart:async';

import 'package:flutter/foundation.dart';

/// Thông báo máy chủ đẩy tới điện thoại này: được giao món cần mua, được mời vào gia đình.
abstract interface class Push {
  /// Nhận được thông báo đẩy. False khi bản này đóng gói không kèm cấu hình Firebase.
  bool get isOn;

  /// Bắt đầu nhận. [register] gửi mã của điện thoại lên máy chủ. Gọi lại nhiều lần không sao, lần trước chưa gửi được thì gửi lại.
  Future<void> turnOn(Future<void> Function(String token) register);

  /// Người này vừa đăng xuất: điện thoại không nhận tin của họ nữa.
  Future<void> turnOff();

  /// Tiêu đề của tin tới lúc app đang mở; Android không tự hiện những tin này.
  Stream<String> get received;

  /// Báo khi người dùng bấm một thông báo.
  Listenable get opened;

  /// Danh sách mua của thông báo vừa bấm. Mỗi lần bấm chỉ trả lời có một lần.
  int? takeOpened();
}

/// Không có thông báo đẩy: bản web, và kiểm thử các phần khác.
class NoPush implements Push {
  const NoPush();

  @override
  bool get isOn => false;
  @override
  Future<void> turnOn(Future<void> Function(String token) register) async {}
  @override
  Future<void> turnOff() async {}
  @override
  Stream<String> get received => const Stream.empty();
  @override
  Listenable get opened => Listenable.merge(const []);
  @override
  int? takeOpened() => null;
}
