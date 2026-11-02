import 'package:di_cho_thong_minh/data/api_client.dart';
import 'package:di_cho_thong_minh/features/meals_tab.dart';
import 'package:di_cho_thong_minh/ui/buttons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

const tabs = ['Đi chợ', 'Tủ lạnh', 'Bữa ăn', 'Gia đình'];

void main() {
  setUpAll(loadFonts);

  testWidgets('đi qua bốn tab, mỗi tab đúng nội dung và đúng một nút chính', (tester) async {
    usePhone(tester);
    await openApp(tester);
    for (final (tab, text, action) in [
      ('Đi chợ', 'Chưa có danh sách nào', 'Tạo danh sách'),
      ('Tủ lạnh', 'Tủ chưa có gì', 'Cất đồ vào tủ'),
      ('Bữa ăn', 'Kế hoạch', 'Tạo danh sách mua'),
      ('Gia đình', 'Chưa có thành viên nào', 'Mời thành viên'),
    ]) {
      await openTab(tester, tab);
      expect(find.text(text), findsOneWidget);
      expect(find.text(action), findsOneWidget);
      await expectTouchTargets(tester);
    }
  });

  testWidgets('nút chưa có chức năng nói rõ là chưa dùng được', (tester) async {
    usePhone(tester);
    await openApp(tester);
    await tester.tap(find.text('Tạo danh sách'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('chưa dùng được'), findsOneWidget);
    await tester.pumpAndSettle();
    final toast = tester.getRect(find.descendant(of: find.byType(SnackBar), matching: find.byType(Material)).first);
    expect(toast.bottom, lessThanOrEqualTo(tester.getRect(find.byType(PrimaryButton).first).top), reason: 'thông báo không được che nút chính');
    await tester.pumpAndSettle(const Duration(seconds: 1));
  });

  testWidgets('máy chủ tắt thì báo lỗi, bật lại rồi bấm Thử lại là vào được', (tester) async {
    usePhone(tester);
    var up = false;
    await openApp(tester, api: ApiClient(client: MockClient((_) async => up ? jsonResponse({'data': {}}) : throw Exception('tắt'))));
    for (final tab in tabs) {
      await openTab(tester, tab);
      expect(find.text('Chưa kết nối được'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
      await expectTouchTargets(tester);
    }
    up = true;
    await tester.tap(find.text('Thử lại'));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Chưa kết nối được'), findsNothing);
    expect(find.text('Mời thành viên'), findsOneWidget);
  });

  testWidgets('nút quay lại của Android đưa về tab đầu', (tester) async {
    usePhone(tester);
    await openApp(tester);
    await openTab(tester, 'Tủ lạnh');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Chưa có danh sách nào'), findsOneWidget);
  });

  testWidgets('xem 7 ngày sau qua cuối năm, chuyển tab về vẫn giữ chỗ đang xem', (tester) async {
    usePhone(tester);
    await openApp(tester);
    await openTab(tester, 'Bữa ăn');
    expect(find.text('27/12 đến 2/1'), findsOneWidget);
    expect(find.text('Nay'), findsOneWidget);
    await tester.tap(find.byTooltip('7 ngày sau'));
    await tester.pumpAndSettle();
    expect(find.text('3/1 đến 9/1'), findsOneWidget);
    expect(find.text('Nay'), findsNothing);
    await openTab(tester, 'Tủ lạnh');
    await openTab(tester, 'Bữa ăn');
    expect(find.text('3/1 đến 9/1'), findsOneWidget);
    await tester.tap(find.text('Công thức'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có công thức nào'), findsOneWidget);
    expect(find.text('Thêm công thức'), findsOneWidget);
  });

  test('lịch bắt đầu từ hôm nay, lùi và tiến đúng 7 ngày', () {
    expect(planDays(kToday, 0).first, DateTime(2026, 12, 27));
    expect(planDays(kToday, 0).last, DateTime(2027, 1, 2));
    expect(planDays(kToday, -1).first, DateTime(2026, 12, 20));
    expect(planDays(kToday, 1).first, DateTime(2027, 1, 3));
    expect([for (var i = 0; i < 7; i++) weekdayShort(DateTime(2026, 12, 21 + i))], ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN']);
  });

  // Tràn bố cục làm kiểm thử tự báo lỗi, nên chỉ cần mở từng màn ở cỡ khó nhất.
  for (final (width, height) in [(320.0, 568.0), (360.0, 640.0), (412.0, 915.0), (844.0, 390.0)]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('không tràn: ${width.toInt()}x${height.toInt()}, chữ x$scale', (tester) async {
        for (final api in [onlineApi, offlineApi]) {
          usePhone(tester, width: width, height: height, textScale: scale);
          await tester.pumpWidget(const SizedBox());
          await openApp(tester, api: api());
          for (final tab in tabs) {
            await openTab(tester, tab);
            await expectTouchTargets(tester);
            expect(tester.takeException(), isNull);
          }
        }
      });
    }
  }
}
