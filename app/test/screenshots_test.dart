@Tags(['screenshot'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';
import 'ui_kit_test.dart' show gallery;

/// Ảnh chuẩn của các màn, đã so với bản thiết kế. Chụp lại: flutter test --update-goldens test/screenshots_test.dart
/// Nét chữ khác nhau đôi chút giữa các hệ điều hành nên ảnh chỉ so được trên Windows.
void main() {
  setUpAll(loadFonts);

  for (final (file, tab) in [('di_cho', 'Đi chợ'), ('tu_lanh', 'Tủ lạnh'), ('bua_an', 'Bữa ăn'), ('gia_dinh', 'Gia đình')]) {
    testWidgets('ảnh $file', (tester) async {
      usePhone(tester);
      await openApp(tester);
      await openTab(tester, tab);
      await settleImages(tester);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$file.png'));
    });
  }

  testWidgets('ảnh mất kết nối', (tester) async {
    usePhone(tester);
    await openApp(tester, api: offlineApi());
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/mat_ket_noi.png'));
  });

  testWidgets('ảnh bộ thành phần', (tester) async {
    usePhone(tester, height: 1240);
    await showWidgetInApp(tester, gallery());
    await settleImages(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/bo_thanh_phan.png'));
  });
}
