import 'package:di_cho_thong_minh/ui/phone_frame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// Cỡ của phần app nằm trong khung, và cỡ mà các màn bên trong tưởng là cả màn hình.
(Size, Size) _sizes(WidgetTester tester) {
  final page = find.byType(Navigator).first;
  return (tester.getSize(page), MediaQuery.sizeOf(tester.element(page)));
}

void main() {
  for (final (name, width, height, expected) in [
    ('điện thoại dọc', 390.0, 844.0, const Size(390, 844)),
    ('điện thoại ngang', 844.0, 390.0, const Size(844, 390)),
    ('laptop', 1366.0, 768.0, const Size(412, 736)),
    ('màn hình lớn', 1920.0, 1080.0, const Size(412, 900)),
  ]) {
    testWidgets('khung app: $name', (tester) async {
      usePhone(tester, width: width, height: height);
      await openApp(tester);
      expect(_sizes(tester), (expected, expected));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('kéo hẹp cửa sổ thì vẫn ở màn đang mở', (tester) async {
    usePhone(tester, width: 1366, height: 768);
    await openApp(tester);
    await openTab(tester, 'Gia đình');
    usePhone(tester);
    await tester.pumpAndSettle();
    expect(find.text('Mời thành viên'), findsOneWidget);
    expect(find.byType(PhoneFrame), findsOneWidget);
  });
}
