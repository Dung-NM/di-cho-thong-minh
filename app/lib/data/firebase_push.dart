import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'push.dart';

/// Nhận thông báo đẩy qua Firebase. Cấu hình lấy từ android/app/google-services.json lúc đóng gói.
class FirebasePush implements Push {
  final _received = StreamController<String>.broadcast();
  final _opened = ValueNotifier(0);
  int? _listId;
  String? _sent, _openedId;
  Future<void> Function(String token)? _register;
  late final Future<bool> _ready = _start();

  /// Bật và tắt lần lượt, để đăng xuất rồi vào lại ngay không xóa nhầm mã mới.
  Future<void> _turn = Future.value();

  @override
  bool isOn = false;
  @override
  Stream<String> get received => _received.stream;
  @override
  Listenable get opened => _opened;

  Future<bool> _start() async {
    try {
      await Firebase.initializeApp();
    } on Object catch (e) {
      debugPrint('Chưa có cấu hình Firebase nên không có thông báo đẩy: $e');
      return false;
    }
    isOn = true;
    final fcm = FirebaseMessaging.instance;
    FirebaseMessaging.onMessage.listen((m) {
      if (m.notification?.title case final title?) _received.add(title);
    });
    FirebaseMessaging.onMessageOpenedApp.listen(_open);
    // ignore: deprecated_member_use
    fcm.onTokenRefresh.listen((token) => _turn = _turn.then((_) => _send(token)));
    fcm.getInitialMessage().then((m) => m == null ? null : _open(m)).ignore(); // app đang tắt, mở bằng cách bấm thông báo
    return true;
  }

  /// Mở app bằng thông báo thì Firebase có thể báo cùng một lần bấm qua cả hai đường.
  void _open(RemoteMessage m) {
    if (m.messageId != null && m.messageId == _openedId) return;
    _openedId = m.messageId;
    _listId = int.tryParse('${m.data['listId']}');
    _opened.value++;
  }

  @override
  int? takeOpened() {
    final id = _listId;
    _listId = null;
    return id;
  }

  Future<void> _send(String token) async {
    final register = _register;
    if (register == null || token == _sent) return;
    try {
      await register(token);
      _sent = token;
    } on Object catch (e) {
      debugPrint('Chưa gửi được mã thiết bị, lần sau mở app gửi lại: $e');
    }
  }

  @override
  Future<void> turnOn(Future<void> Function(String token) register) => _turn = _turn.then((_) async {
    _register = register;
    if (_sent != null || !await _ready) return;
    try {
      // ignore: deprecated_member_use
      if (await FirebaseMessaging.instance.getToken() case final token?) await _send(token);
    } on Object catch (e) {
      debugPrint('Chưa lấy được mã thiết bị: $e'); // mất mạng, hoặc máy không có dịch vụ của Google
    }
  });

  @override
  Future<void> turnOff() {
    _register = null;
    _listId = null;
    return _turn = _turn.then((_) async {
      if (_sent == null) return;
      _sent = null;
      try {
        // ignore: deprecated_member_use
        await FirebaseMessaging.instance.deleteToken(); // máy chủ chưa kịp biết đã đăng xuất thì tin cũng không tới
      } on Object catch (e) {
        debugPrint('Chưa xóa được mã thiết bị: $e');
      }
    });
  }
}
