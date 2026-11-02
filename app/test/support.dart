import 'dart:convert';
import 'dart:io';

import 'package:di_cho_thong_minh/app.dart';
import 'package:di_cho_thong_minh/data/api_client.dart';
import 'package:di_cho_thong_minh/ui/theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

/// Chủ Nhật 27/12/2026: bảy ngày tới vắt qua cuối năm, dễ lộ lỗi tính ngày.
final kToday = DateTime(2026, 12, 27, 9);

http.Response jsonResponse(Object body, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), status);

ApiClient onlineApi() => ApiClient(client: MockClient((_) async => jsonResponse({'data': {'status': 'ok'}})));
ApiClient offlineApi() => ApiClient(client: MockClient((_) async => throw const SocketException('tắt')));

/// Nạp phông thật; không có bước này chữ trong kiểm thử là các ô vuông, đo tràn chữ sẽ sai.
Future<void> loadFonts() async {
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font in (family['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

void usePhone(WidgetTester tester, {double width = 390, double height = 844, double textScale = 1}) {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = Size(width * 2, height * 2);
  tester.view.padding = const FakeViewPadding(top: 48, bottom: 32); // thanh trạng thái và thanh điều hướng
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

/// Hình SVG giải mã ngoài đồng hồ giả của kiểm thử nên phải chờ bằng thời gian thật.
Future<void> settleImages(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
  }
}

Future<void> openApp(WidgetTester tester, {ApiClient? api}) async {
  await tester.pumpWidget(DiChoApp(api: api ?? onlineApi(), today: kToday));
  await tester.pump();
  await tester.pump();
}

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: find.byType(Scaffold), matching: find.text(label)).last);
  await tester.pumpAndSettle();
}

Future<void> showWidgetInApp(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: Scaffold(body: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: child))),
  ),
);

/// Mọi vùng bấm đang hiện phải cao và rộng ít nhất 48.
Future<void> expectTouchTargets(WidgetTester tester) async {
  final handle = tester.ensureSemantics();
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  handle.dispose();
}
