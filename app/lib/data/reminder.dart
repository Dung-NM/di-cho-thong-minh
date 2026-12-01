import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'dates.dart';
import 'fridge.dart';
import 'local_store.dart';
import 'models.dart';
import 'token_store.dart';

/// Lời nhắc hết hạn của một ngày, gộp mọi món (FR-09, BR-11).
typedef Reminder = ({String title, String body});

/// Một cách đưa lời nhắc tới người dùng. Thêm cách mới thì thêm một lớp vào danh sách ở main.dart (NFR-08).
abstract interface class ReminderChannel {
  Future<void> send(Reminder reminder);
}

/// Việc nhắc hạn trên điện thoại: hẹn giờ, quyền hiện thông báo, và báo khi người dùng bấm vào thông báo.
abstract interface class Reminders {
  /// Bắt đầu nhắc mỗi sáng. Gọi lại nhiều lần không sao.
  Future<void> turnOn();

  /// Ngừng nhắc và gỡ thông báo đang hiện.
  Future<void> turnOff();

  Future<ReminderStatus> status();

  /// Đã mời bật thông báo rồi, lần sau không mời nữa.
  Future<void> markOffered();

  /// Hỏi quyền; Android không cho hỏi nữa thì mở cài đặt. Xong thì xem lại [status].
  Future<void> enable();

  /// Báo khi người dùng bấm thông báo lúc app đang chạy.
  Listenable get opened;

  /// App vừa được mở từ thông báo? Mỗi lần bấm chỉ trả lời có một lần.
  Future<bool> takeOpened();
}

/// [allowed]: điện thoại cho hiện thông báo. [canAsk]: chưa cho nhưng còn được hỏi. [offered]: app đã mời bật rồi.
typedef ReminderStatus = ({bool allowed, bool canAsk, bool offered});

/// Không nhắc gì, cho kiểm thử các phần khác.
class NoReminders implements Reminders {
  const NoReminders();

  @override
  Future<void> turnOn() async {}
  @override
  Future<void> turnOff() async {}
  @override
  Future<ReminderStatus> status() async => (allowed: true, canAsk: false, offered: true);
  @override
  Future<void> markOffered() async {}
  @override
  Future<void> enable() async {}
  @override
  Listenable get opened => Listenable.merge(const []);
  @override
  Future<bool> takeOpened() async => false;
}

const _maxNames = 12;

/// Tên đứng sau dấu phẩy thì viết thường, trừ tên viết hoa cả chữ như KFC.
String _midSentence(String name) => RegExp(r'^\p{Lu}(\p{Ll}|$)', unicode: true).hasMatch(name) ? name[0].toLowerCase() + name.substring(1) : name;

/// Lời nhắc gộp mọi món sắp hết hạn; null khi không có món nào.
///
/// Giống hệt backend/src/rules/reminder.js, dùng lúc mất mạng. Cả hai cùng được kiểm bằng backend/test/reminder_cases.json.
Reminder? reminderOf(Iterable<({String name, DateTime? expiresOn})> items, int warnDays, DateTime today) {
  final due = <({String name, int left})>[
    for (final i in items)
      if (Freshness.of(i.expiresOn, today, warnDays) == Freshness.expiring) (name: i.name, left: daysBetween(today, i.expiresOn!)),
  ];
  if (due.isEmpty) return null;
  final days = <int, Map<String, int>>{};
  // Lần lượt từng ngày để các món cùng ngày giữ thứ tự trong tủ.
  final sorted = [for (var d = 0; d <= warnDays; d++) ...due.where((i) => i.left == d)];
  for (final i in sorted.take(_maxNames)) {
    (days[i.left] ??= {}).update(i.name, (n) => n + 1, ifAbsent: () => 1);
  }
  final parts = [
    for (final MapEntry(key: left, value: names) in days.entries)
      '${[for (final (i, MapEntry(key: name, value: times)) in names.entries.indexed) (i == 0 ? name : _midSentence(name)) + (times > 1 ? ' ($times lần cất)' : '')].join(', ')} '
          '${left == 0 ? 'hết hạn hôm nay' : 'còn $left ngày'}.',
    if (sorted.length > _maxNames) 'Và ${sorted.length - _maxNames} món khác.',
  ];
  return (title: '${sorted.length} món sắp hết hạn', body: parts.join(' '));
}

/// Tới giờ nhắc: hỏi máy chủ, mất mạng thì tính theo dữ liệu giữ trên máy, rồi đưa ra mọi [channels].
Future<void> runReminder({required ApiClient api, required TokenStore tokens, required LocalStore local, required List<ReminderChannel> channels, DateTime Function() now = DateTime.now}) async {
  api.token = await tokens.read();
  if (api.token == null) return;
  Reminder? reminder;
  try {
    final json = (await api.post('/household/reminder') as Json)['reminder'] as Json?;
    reminder = json == null ? null : (title: json['title'] as String, body: json['body'] as String);
  } on ApiException catch (e) {
    // Bị từ chối là phiên đã hết hoặc không còn trong nhà: không được nhắc đồ của nhà đó nữa.
    if (!e.offline && e.status < 500) return;
    reminder = await _savedReminder(local, dayOf(now()));
  }
  if (reminder == null) return;
  for (final channel in channels) {
    try {
      await channel.send(reminder);
    } on Object catch (e) {
      debugPrint('Một kênh nhắc hạn bị lỗi: $e'); // kênh khác vẫn phải tới
    }
  }
}

Future<Reminder?> _savedReminder(LocalStore local, DateTime today) async {
  try {
    final (me, home) = (await local.read(Saved.me), await local.read(Saved.home));
    if (me == null || home == null) return null;
    final who = Snapshot.fromJson(jsonDecode(me) as Json), saved = jsonDecode(home) as Json;
    if (who.household == null || saved['owner'] != homeOwner(who.me, who.household!)) return null;
    final fridge = Fridge.fromJson(saved['data'] as Json);
    return reminderOf([for (final i in fridge.items) (name: fridge.catalog.foodOf(i.foodId).name, expiresOn: i.expiresOn), for (final l in fridge.leftovers) (name: l.name, expiresOn: l.expiresOn)], who.household!.warnDays, today);
  } on Object catch (e) {
    debugPrint('Không đọc được dữ liệu trên máy để nhắc hạn: $e');
    return null;
  }
}

/// Dữ liệu giữ trên máy là của người nào, ở nhà nào.
String homeOwner(Me me, Household household) => '${me.id}-${household.id}';
