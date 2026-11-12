import 'dart:async';

import 'package:flutter/foundation.dart';

// Ngày trong app là DateTime lúc 0 giờ; gửi máy chủ dạng 'YYYY-MM-DD'.

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
int daysBetween(DateTime from, DateTime to) => DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

DateTime parseDay(String ymd) {
  final [y, m, d] = [for (final part in ymd.split('-')) int.parse(part)];
  return DateTime(y, m, d);
}

String formatDay(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

String shortDate(DateTime d) => '${d.day}/${d.month}';
String weekdayShort(DateTime d) => d.weekday == DateTime.sunday ? 'CN' : 'T${d.weekday + 1}';

/// "29/12"; cách hôm nay gần một năm trở lên thì thêm năm cho khỏi nhầm.
String dateNear(DateTime d, DateTime today) => daysBetween(today, d).abs() < 300 ? shortDate(d) : '${shortDate(d)}/${d.year}';

/// Hôm nay. App mở qua nửa đêm hoặc mở lại vào hôm sau thì báo để mọi màn tính lại.
class Today extends ValueNotifier<DateTime> {
  Today([this._now = DateTime.now]) : super(dayOf(_now())) {
    _arm();
  }

  final DateTime Function() _now;
  late Timer _timer;

  void _arm() {
    final now = _now();
    _timer = Timer(addDays(dayOf(now), 1).difference(now) + const Duration(seconds: 1), check);
  }

  /// Máy ngủ thì đồng hồ hẹn không chạy, nên lúc mở lại app cũng phải gọi.
  void check() {
    _timer.cancel();
    _arm();
    value = dayOf(_now());
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }
}
