import 'package:material_ui/material_ui.dart';

import '../../data/catalog.dart';
import '../../ui/inputs.dart';
import 'ladder.dart';

/// Số ngày để được ở ngăn mát, ngăn đá, kệ bếp; hoặc không cần hạn dùng (BR-10).
class ShelfLifeEditor extends StatelessWidget {
  const ShelfLifeEditor({super.key, required this.value, required this.onChanged});

  final ShelfLife value;
  final ValueChanged<ShelfLife> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SwitchLine(
        label: 'Không cần hạn dùng',
        value: !value.needsExpiry,
        // Giữ lại số ngày để tắt nhầm rồi bật lại không mất.
        onChanged: (off) => onChanged(ShelfLife(needsExpiry: !off, days: value.days)),
      ),
      if (value.needsExpiry)
        for (final p in Place.values) ...[
          const SizedBox(height: 8),
          SettingLine(
            label: p.label,
            child: QuantityStepper(
              value: value.days[p] == null ? 'Không gợi ý' : '${value.days[p]} ngày',
              minValueWidth: 104,
              minusLabel: 'Giảm số ngày ${p.label}',
              plusLabel: 'Tăng số ngày ${p.label}',
              onMinus: value.days[p] == null ? null : () => onChanged(value.withDays(p, Ladder.days.down(value.days[p]!))),
              onPlus: () => onChanged(value.withDays(p, Ladder.days.up(value.days[p] ?? 0))),
            ),
          ),
        ],
    ],
  );
}
