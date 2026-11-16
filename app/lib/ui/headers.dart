import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'buttons.dart';
import 'tokens.dart';

/// Dải hoa văn viền gốm dưới đầu trang.
class PatternStrip extends StatelessWidget {
  const PatternStrip({super.key});

  @override
  Widget build(BuildContext context) =>
      const ExcludeSemantics(child: SizedBox(height: 12, width: double.infinity, child: CustomPaint(painter: _PatternPainter())));
}

class _PatternPainter extends CustomPainter {
  const _PatternPainter();

  static const _step = 20.0;

  @override
  void paint(Canvas canvas, Size size) {
    final green = Paint()..color = AppColors.green;
    final dot = Paint()..color = AppColors.patternDot;
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 1), green);
    canvas.drawRect(Rect.fromLTWH(0, size.height - 1, size.width, 1), green);
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += _step) {
      canvas.drawPath(
        Path()
          ..moveTo(x + 5, y)
          ..quadraticBezierTo(x + 10, y - 5, x + 15, y)
          ..quadraticBezierTo(x + 10, y + 5, x + 5, y),
        green,
      );
      canvas.drawCircle(Offset(x + _step, y), 2, dot);
    }
  }

  @override
  bool shouldRepaint(_PatternPainter oldDelegate) => false;
}

/// Đầu trang của bốn tab chính.
class TabHeader extends StatelessWidget {
  const TabHeader(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.surface,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            // Tiêu đề vốn đã to: chữ hệ thống lớn chỉ phóng tới 1,3 lần để chừa chỗ cho nội dung.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Semantics(header: true, child: Text(title, style: AppText.tabTitle)),
            ),
          ),
        ),
        const PatternStrip(),
      ],
    ),
  );
}

/// Đầu trang của màn hình con. [canGoBack] tắt khi không có chỗ nào để quay lại.
class PageHeader extends StatelessWidget {
  const PageHeader(this.title, {super.key, this.subtitle, this.trailing, this.onBack, this.canGoBack = true, this.bottom});

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onBack;
  final bool canGoBack;

  /// Phần nằm ngay dưới tiêu đề, cùng nền trắng; có nó thì đầu trang kết thúc bằng dải hoa văn.
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.surface,
    child: bottom == null
        ? _title(context)
        : Column(
            children: [
              _title(context),
              Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 14), child: bottom),
              const PatternStrip(),
            ],
          ),
  );

  Widget _title(BuildContext context) => SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(4, 8, 8, bottom == null ? 12 : 4),
        child: Row(
          children: [
            if (canGoBack)
              AppIconButton(icon: LucideIcons.arrowLeft, label: 'Quay lại', color: AppColors.green, onPressed: onBack ?? () => Navigator.of(context).maybePop())
            else
              const SizedBox(height: kMinTouch, width: 8),
            const SizedBox(width: 4),
            Expanded(
              // Như [TabHeader]: tên món dài mà chữ phóng hết cỡ sẽ chiếm cả màn hình.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(header: true, child: Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.pageTitle)),
                    if (subtitle != null) Text(subtitle!, style: AppText.small),
                  ],
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
  );
}
