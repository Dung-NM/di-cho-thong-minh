import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'reminder.dart';

/// Nói chuyện với phần Android, xem Reminders.kt và MainActivity.kt.
const _android = MethodChannel('com.dichothongminh.app/reminders');

/// Nhắc bằng thông báo của điện thoại, máy tự hẹn giờ nên không cần dịch vụ nào khác.
class PhoneReminders implements Reminders {
  PhoneReminders() {
    _android.setMethodCallHandler((call) async {
      if (call.method == 'opened') _opened.value++;
    });
  }

  final _opened = ValueNotifier(0);

  @override
  Listenable get opened => _opened;

  @override
  Future<void> turnOn() => _android.invokeMethod('turnOn');
  @override
  Future<void> turnOff() => _android.invokeMethod('turnOff');
  @override
  Future<void> markOffered() => _android.invokeMethod('markOffered');
  @override
  Future<void> enable() => _android.invokeMethod('enable');
  @override
  Future<bool> takeOpened() async => await _android.invokeMethod<bool>('takeOpened') ?? false;

  @override
  Future<ReminderStatus> status() async {
    final s = (await _android.invokeMapMethod<String, bool>('status'))!;
    return (allowed: s['allowed']!, canAsk: s['canAsk']!, offered: s['offered']!);
  }
}

/// Chạy nền: hiện thông báo trên điện thoại.
class PhoneChannel implements ReminderChannel {
  const PhoneChannel();

  @override
  Future<void> send(Reminder reminder) => _android.invokeMethod('show', {'title': reminder.title, 'body': reminder.body});

  /// Báo Android là đã xong để tắt phần chạy nền.
  static Future<void> done() => _android.invokeMethod('done');
}
