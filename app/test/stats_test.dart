import 'package:di_cho_thong_minh/data/stats.dart';
import 'package:di_cho_thong_minh/ui/panels.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Map<String, dynamic> _count(int foodId, int times, List<(num, int)> amounts, {int? spent, bool? expired}) => {
  'foodId': foodId, 'times': times, 'spent': ?spent, 'expired': ?expired, //
  'amounts': [for (final (quantity, unit) in amounts) {'quantity': quantity, 'unitId': unit}],
};

Map<String, dynamic> _period(String from, String to, {int spent = 0, int unpriced = 0, List<Object> bought = const [], List<Object> used = const [], List<Object> wasted = const [], List<Object> dishes = const []}) => {
  'from': from, 'to': to, 'spent': spent, 'unpriced': unpriced, 'bought': bought, 'used': used, 'wasted': wasted, 'wastedDishes': dishes, //
};

/// Sáu tháng, tháng 7 chỉ để so sánh.
Map<String, dynamic> statsJson() => {
  'catalog': catalogJson(),
  'periods': [
    _period('2026-07-01', '2026-07-31', spent: 900000, used: [_count(1, 2, [(400, 1)])]),
    _period('2026-08-01', '2026-08-31', spent: 1320000, used: [_count(1, 3, [(600, 1)]), _count(7, 1, [(3, 5)])], wasted: [_count(10, 1, [(200, 1)], expired: true)]),
    _period('2026-09-01', '2026-09-30'),
    _period('2026-10-01', '2026-10-31', spent: 850000, used: [_count(7, 4, [(9, 5)])], wasted: [_count(10, 1, [(200, 1)], expired: true), _count(9, 2, [(2, 6)], expired: false), _count(7, 1, [(2, 5)], expired: true)]),
    _period('2026-11-01', '2026-11-30', spent: 1640000, bought: [_count(1, 3, [(1.2, 2)], spent: 384000)], used: [_count(7, 5, [(12, 5)]), _count(1, 2, [(500, 1)])]),
    _period(
      '2026-12-01', '2026-12-31', spent: 1245000, unpriced: 2, //
      bought: [
        _count(1, 2, [(900, 1)], spent: 288000), _count(6, 1, [(800, 1)], spent: 120000), _count(2, 2, [(1, 2)], spent: 170000), _count(7, 2, [(20, 5)], spent: 76000), _count(10, 3, [(1.4, 2)], spent: 49000), //
        _count(9, 1, [(500, 1), (2, 6)]),
      ],
      used: [_count(7, 6, [(15, 5)]), _count(10, 4, [(900, 1)]), _count(9, 3, [(3, 6)]), _count(1, 3, [(700, 1)])],
      wasted: [_count(10, 2, [(300, 1)], expired: true), _count(9, 1, [(1, 6)], expired: false)],
      dishes: [{'name': 'Canh chua cá lóc', 'servings': 2, 'expired': true}],
    ),
  ],
};

FakeServer _server([Map<String, dynamic>? stats]) => FakeServer()..on['GET /household/stats'] = (_) => jsonResponse({'data': stats ?? statsJson()});

Future<void> _open(WidgetTester tester, FakeServer server) async {
  await openApp(tester, server: server);
  await openTab(tester, 'Gia đình');
  await tapVisible(tester, find.text('Thống kê'));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);

  test('tiền gọn trên đầu cột', () {
    expect([for (final n in [0, 500, 85000, 999400, 999600, 1240000, 12000000]) shortMoney(n)], ['0', '500', '85k', '999k', '1tr', '1,2tr', '12tr']);
  });

  test('tên kỳ, số món bỏ đi, loại dùng nhiều', () {
    final s = Stats.fromJson(statsJson(), StatsBy.month);
    expect([s.name(5), s.name(4), s.shortName(5)], ['tháng này', 'tháng 11', 'Th 12']);
    expect([s.periods[5].expiredCount, s.periods[5].otherWasteCount], [2, 1]);
    final order = [for (final c in s.categoriesUsed(5)) s.periods[5].usedIn(c.id, s.catalog)];
    expect(order, [...order]..sort((a, b) => b.compareTo(a)));
    expect(order.fold(0, (a, b) => a + b), 16);
    final week = Stats.fromJson(statsJson(), StatsBy.week);
    expect([week.name(5), week.name(4), week.shortName(4)], ['tuần này', 'tuần 1/11', '1/11']);
    expect(s.periods[5].bought.last.amountText(s.catalog), '500 g và 2 củ');
  });

  testWidgets('bấm cột thì cả trang theo tháng đó; đổi sang tuần thì tải theo tuần', (tester) async {
    usePhone(tester, height: 2200);
    final server = _server();
    await _open(tester, server);
    expect(server.query, {'by': 'month'});
    expect(find.text('Chi tiêu tháng này'), findsOneWidget);
    expect(find.text('1.245.000 đ'), findsOneWidget);
    expect(find.text('Tính đến hôm nay. 2 món chưa ghi giá nên chưa tính vào.'), findsOneWidget);
    expect(find.text('2 món do quá hạn.'), findsOneWidget);
    expect(find.text('Món đã nấu · 2 phần'), findsOneWidget);
    await expectTouchTargets(tester);
    await _tap(tester, find.text('Xem cả 6 món'));
    expect(find.text('500 g và 2 củ'), findsOneWidget);

    await _tap(tester, find.bySemanticsLabel('Tháng 11, chi 1.640.000 đ'));
    expect(find.text('Nhiều hơn tháng 10 790.000 đ.'), findsOneWidget);
    expect(find.text('Không bỏ món nào'), findsOneWidget);
    expect(find.text('Tháng 10 bỏ 3 món.'), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('Tháng 9, bỏ 0 món, 0 món quá hạn'));
    expect(find.text('Chi tiêu tháng 9'), findsOneWidget);
    expect(find.text('Chưa đánh dấu mua món nào.'), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel(RegExp('^Tháng 8, chi'))); // cột đầu vẫn có tháng 7 để so
    expect(find.text('Nhiều hơn tháng 7 420.000 đ.'), findsOneWidget);

    await _tap(tester, find.text('Tuần'));
    expect(server.query, {'by': 'week'});
    expect(find.text('Chi tiêu tuần này'), findsOneWidget);
    await _tap(tester, find.text('Tháng'));
    expect(server.count('GET /household/stats'), 2); // đã tải rồi thì không tải lại
  });

  testWidgets('chưa có số liệu, mất mạng rồi thử lại', (tester) async {
    usePhone(tester);
    final empty = {...statsJson(), 'periods': [for (var i = 1; i <= 6; i++) _period('2026-0$i-01', '2026-0$i-28')]};
    final server = _server(empty);
    await _open(tester, server);
    expect(find.text('Chưa có gì để thống kê'), findsOneWidget);
    await _tap(tester, find.byTooltip('Quay lại'));
    server.offline = true;
    await _tap(tester, find.text('Thống kê'));
    expect(find.text('Chưa tải được thống kê'), findsOneWidget);
    server
      ..offline = false
      ..on['GET /household/stats'] = (_) => jsonResponse({'data': statsJson()});
    await _tap(tester, find.text('Thử lại'));
    expect(find.text('Chi tiêu tháng này'), findsOneWidget);
    expect(find.byType(Panel), findsWidgets);
  });

  for (final (width, height, scale) in [(320.0, 568.0, 1.0), (320.0, 568.0, 2.0), (390.0, 844.0, 1.3), (600.0, 960.0, 1.0)]) {
    testWidgets('không tràn: ${width.toInt()}x${height.toInt()}, chữ x$scale', (tester) async {
      usePhone(tester, width: width, height: height, textScale: scale);
      await _open(tester, _server());
      await expectTouchTargets(tester);
      for (var i = 0; i < 12; i++) {
        await tester.drag(find.byKey(const PageStorageKey(StatsBy.month)), const Offset(0, -350));
        await tester.pumpAndSettle();
      }
      expect(find.text('Lý do khác').hitTestable().evaluate().isNotEmpty || find.text('Canh chua cá lóc').hitTestable().evaluate().isNotEmpty, isTrue);
      await expectTouchTargets(tester);
    });
  }
}
