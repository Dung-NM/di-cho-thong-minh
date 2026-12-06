import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Một cột: [parts] xếp chồng từ dưới lên, màu theo [ColumnChart.colors].
typedef ChartColumn = ({String label, List<double> parts, String cap, String spoken});

/// Biểu đồ cột, bấm vào cột để chọn. Số nằm ngay trên đầu cột nên không cần trục đứng.
class ColumnChart extends StatelessWidget {
  const ColumnChart({super.key, required this.columns, required this.colors, required this.selected, required this.onSelect});

  final List<ChartColumn> columns;
  final List<Color> colors;
  final int selected;
  final ValueChanged<int> onSelect;

  static const _plot = 112.0;

  @override
  Widget build(BuildContext context) {
    final top = columns.map((c) => c.parts.fold(0.0, (a, b) => a + b)).reduce(max);
    // Chữ trong biểu đồ chỉ phóng tới 1,3 lần để các cột không lệch nhau; số đầy đủ có ở phần chữ cạnh biểu đồ.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (i, c) in columns.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                label: c.spoken,
                excludeSemantics: true,
                onTap: () => onSelect(i),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.field),
                  onTap: () => onSelect(i),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 4),
                      FittedBox(fit: BoxFit.scaleDown, child: Text(c.cap, maxLines: 1, style: AppText.nav.copyWith(color: i == selected ? AppColors.ink : AppColors.muted, fontWeight: i == selected ? FontWeight.w700 : FontWeight.w500))),
                      const SizedBox(height: 4),
                      CustomPaint(painter: _ColumnPainter(c.parts, colors, top), size: Size(double.infinity, top == 0 ? 1 : _plot * c.parts.fold(0.0, (a, b) => a + b) / top)),
                      const Divider(height: 1, thickness: 1, color: AppColors.controlBorder),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                        decoration: BoxDecoration(color: i == selected ? AppColors.sunSoft : null, borderRadius: BorderRadius.circular(8)),
                        child: FittedBox(fit: BoxFit.scaleDown, child: Text(c.label, maxLines: 1, style: AppText.nav.copyWith(color: i == selected ? AppColors.onSun : AppColors.muted, fontWeight: i == selected ? FontWeight.w700 : FontWeight.w500))),
                      ),
                      const SizedBox(height: 4),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ColumnPainter extends CustomPainter {
  const _ColumnPainter(this.parts, this.colors, this.top);

  final List<double> parts;
  final List<Color> colors;
  final double top;

  static const _width = 24.0, _gap = 2.0, _corner = Radius.circular(4);

  @override
  void paint(Canvas canvas, Size size) {
    final total = parts.fold(0.0, (a, b) => a + b), left = (size.width - _width) / 2;
    if (total == 0) return;
    var bottom = size.height;
    final last = parts.lastIndexWhere((p) => p > 0);
    for (final (i, part) in parts.indexed) {
      if (part == 0) continue;
      final height = size.height * part / total, corner = i == last ? _corner : Radius.zero;
      // Phần trên cùng bo góc; giữa hai phần hở 2 px.
      final area = Rect.fromLTRB(left, bottom - height + (i == last ? 0 : _gap), left + _width, bottom);
      canvas.drawRRect(RRect.fromRectAndCorners(area, topLeft: corner, topRight: corner), Paint()..color = colors[i]);
      bottom -= height;
    }
  }

  @override
  bool shouldRepaint(_ColumnPainter old) => old.parts != parts || old.top != top;
}

/// Năm vạch nhỏ cho thấy lên hay xuống; vạch đang chọn đậm hơn. Luôn đi kèm chữ nên trình đọc màn hình bỏ qua.
class MiniColumns extends StatelessWidget {
  const MiniColumns(this.values, {super.key, required this.selected});

  final List<int> values;
  final int selected;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: CustomPaint(size: const Size(58, 32), painter: _MiniPainter(values, selected)));
}

class _MiniPainter extends CustomPainter {
  const _MiniPainter(this.values, this.selected);

  final List<int> values;
  final int selected;

  @override
  void paint(Canvas canvas, Size size) {
    final top = max(1, values.reduce(max)), step = size.width / values.length;
    for (final (i, v) in values.indexed) {
      final height = v == 0 ? 1.0 : max(3.0, size.height * v / top), left = step * i + (step - 8) / 2;
      canvas.drawRRect(
        RRect.fromRectAndCorners(Rect.fromLTRB(left, size.height - height, left + 8, size.height), topLeft: const Radius.circular(2), topRight: const Radius.circular(2)),
        Paint()..color = i == selected ? AppColors.green : AppColors.controlBorder,
      );
    }
  }

  @override
  bool shouldRepaint(_MiniPainter old) => old.values != values || old.selected != selected;
}

/// Chú thích màu; chữ luôn màu mực, chấm bên cạnh mới mang màu của biểu đồ.
class ChartLegend extends StatelessWidget {
  const ChartLegend(this.entries, {super.key});

  final List<(Color, String)> entries;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    runSpacing: 4,
    children: [
      for (final (color, name) in entries)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 6),
            Flexible(child: Text(name, style: AppText.small)),
          ],
        ),
    ],
  );
}
