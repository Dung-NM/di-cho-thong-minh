import 'dart:io';

import 'package:di_cho_thong_minh/ui/buttons.dart';
import 'package:di_cho_thong_minh/ui/food_art.dart';
import 'package:di_cho_thong_minh/ui/headers.dart';
import 'package:di_cho_thong_minh/ui/inputs.dart';
import 'package:di_cho_thong_minh/ui/overlays.dart';
import 'package:di_cho_thong_minh/ui/panels.dart';
import 'package:di_cho_thong_minh/ui/tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

const longName = 'Thịt ba chỉ bò Mỹ cắt lát mỏng nhúng lẩu loại đặc biệt';

Widget gallery({VoidCallback? onTap}) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  spacing: 16,
  children: [
    const PageHeader(longName, subtitle: 'Đang mua, 12 trên 30 món'),
    const PatternStrip(),
    PrimaryButton('Lưu', onPressed: onTap ?? () {}),
    PrimaryButton('Đang lưu', busy: true, onPressed: onTap ?? () {}),
    const PrimaryButton('Chưa bấm được', onPressed: null),
    SecondaryButton('Lấy ra khỏi tủ', icon: LucideIcons.package, onPressed: () {}),
    Align(alignment: Alignment.centerLeft, child: LinkButton('Hủy', onPressed: () {})),
    const SearchField(hint: 'Tìm món'),
    const LabeledField(label: 'Email', hint: 'ten@email.com', error: 'Email này chưa đúng, bạn kiểm tra lại phần sau dấu @ nhé.'),
    SegmentedTabs(labels: const ['Kế hoạch', 'Công thức'], index: 0, onChanged: (_) {}),
    Wrap(spacing: 8, runSpacing: 8, children: [for (final (i, n) in ['Ngăn mát', 'Ngăn đá', 'Kệ bếp', 'g'].indexed) ChoicePill(n, selected: i == 0, onTap: () {})]),
    NoteBox(icon: LucideIcons.circleAlert, text: 'Còn 2 món đã quá hạn trong tủ.', action: LinkButton('Xem', onPressed: () {})),
    Panel(
      children: [
        ListRow(
          leading: const FoodTile('thitbo', tint: Color(0xFFFADFDC)),
          title: longName,
          subtitle: 'Ngăn mát, còn 2 ngày, ước tính',
          trailing: AppIconButton.add(label: 'Thêm $longName', onPressed: () {}),
        ),
        ListRow(title: 'Rau muống', selected: true, showChevron: true, onTap: () {}),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Align(alignment: Alignment.centerRight, child: QuantityStepper(value: '1.250,5 g', onMinus: null, onPlus: () {})),
        ),
      ],
    ),
  ],
);

void main() {
  setUpAll(loadFonts);

  for (final (width, scale) in [(320.0, 1.0), (320.0, 2.0), (390.0, 1.0), (412.0, 1.5)]) {
    testWidgets('bộ thành phần không tràn, đủ vùng chạm: ${width.toInt()}, chữ x$scale', (tester) async {
      usePhone(tester, width: width, height: 2600, textScale: scale);
      await showWidgetInApp(tester, gallery());
      await expectTouchTargets(tester);
    });
  }

  // Tính trên bảng màu thay vì đo điểm ảnh: phép đo có sẵn của Flutter lấy nhầm màu ở viền chữ đã làm mờ.
  test('mọi cặp chữ và nền đạt tương phản 4,5:1', () {
    double contrast(Color a, Color b) {
      final (x, y) = (a.computeLuminance() + 0.05, b.computeLuminance() + 0.05);
      return x > y ? x / y : y / x;
    }

    const light = [AppColors.surface, AppColors.ground, AppColors.selected];
    final pairs = [
      for (final bg in light)
        for (final fg in [AppColors.ink, AppColors.muted, AppColors.green, AppColors.danger, AppColors.warning]) (fg, bg),
      (AppColors.chevron, AppColors.surface), // chữ gợi ý trong ô nhập
      (AppColors.surface, AppColors.green),
      (AppColors.surface, AppColors.danger),
      (AppColors.surface, AppColors.ink),
      (AppColors.toastAction, AppColors.ink),
      (AppColors.onSun, AppColors.sunSoft),
      (AppColors.onSun, AppColors.sun),
      (AppColors.ink, AppColors.track),
      (AppColors.onNeutral, AppColors.neutral),
      (AppColors.onDisabled, AppColors.disabled),
      (AppColors.onNote, AppColors.noteBackground),
      (AppColors.green, AppColors.noteBackground),
      (AppColors.onGood, AppColors.goodBackground),
    ];
    for (final (fg, bg) in pairs) {
      expect(contrast(fg, bg), greaterThanOrEqualTo(4.5), reason: '$fg trên $bg');
    }
  });

  testWidgets('nút đang xử lý không bấm lại được', (tester) async {
    var taps = 0;
    await showWidgetInApp(tester, PrimaryButton('Lưu', busy: true, onPressed: () => taps++));
    await tester.tap(find.byType(PrimaryButton));
    expect(taps, 0);
  });

  testWidgets('thông báo hoàn tác ở lại đủ 10 giây rồi tự tắt, bấm được', (tester) async {
    var undone = 0;
    await showWidgetInApp(tester, Builder(builder: (c) => LinkButton('Mua', onPressed: () => showToast(c, 'Đã mua', onUndo: () => undone++))));
    await tester.tap(find.text('Mua'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 9));
    expect(find.text('Hoàn tác'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Hoàn tác'), findsNothing);
    await tester.tap(find.text('Mua'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(undone, 1);
  });

  testWidgets('bảng dưới: mở bàn phím vẫn thấy ô nhập, có nút đóng', (tester) async {
    usePhone(tester, width: 320, height: 568, textScale: 1.3);
    await showWidgetInApp(
      tester,
      Builder(builder: (c) => LinkButton('Mở', onPressed: () => showAppSheet<void>(c, title: 'Thêm $longName', child: const LabeledField(label: 'Số lượng')))),
    );
    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 500);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(find.byType(TextField)).dy, lessThanOrEqualTo(568 - 250));
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
  });

  test('danh sách tên hình khớp với tệp trong assets/art', () {
    final files = Directory('assets/art').listSync().map((f) => f.uri.pathSegments.last).where((n) => n.endsWith('.svg')).map((n) => n.replaceAll('.svg', '')).toSet();
    expect(FoodArt.names, files);
    expect(FoodArt.assetOf('ten-la'), 'assets/art/${FoodArt.fallback}.svg');
  });
}
