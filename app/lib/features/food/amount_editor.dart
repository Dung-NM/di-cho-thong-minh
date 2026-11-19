import 'package:flutter/widgets.dart';

import '../../data/catalog.dart';
import '../../data/fridge.dart';
import '../../data/text.dart';
import '../../ui/inputs.dart';

/// Số lượng đang nhập của một món. Đổi đơn vị thì số được đổi theo nếu quy đổi được.
class AmountEditor {
  AmountEditor(this.catalog, this.food, double quantity, int unitId) {
    reset(quantity, unitId);
  }

  final Catalog catalog;
  final Food food;
  final controller = TextEditingController();
  late int unitId;

  /// Số người dùng nhập và đơn vị lúc nhập. Đổi đơn vị luôn tính từ đây nên đổi qua lại không lệch số.
  late ({double quantity, int unitId}) _typed;

  Unit get unit => catalog.unitOf(unitId);

  /// Null khi để trống, bằng 0 hoặc không phải số (BR-01).
  double? get quantity {
    final n = parseNumber(controller.text);
    return n == null || n < 0.001 ? null : n;
  }

  String? get error => quantity == null ? 'Số lượng phải lớn hơn 0' : null;

  void reset(double quantity, int unit) {
    _typed = (quantity: quantity, unitId: unit);
    unitId = unit;
    controller.text = formatNumber(quantity);
  }

  void typed() {
    if (quantity case final q?) _typed = (quantity: q, unitId: unitId);
  }

  void setQuantity(double q) {
    controller.text = formatNumber(q);
    typed();
  }

  void setUnit(int id) {
    unitId = id;
    final q = convertAmount(food, _typed.quantity, catalog.unitOf(_typed.unitId), unit);
    if (q != null && quantity != null) controller.text = formatNumber(q);
  }

  void dispose() => controller.dispose();
}

/// Dòng nhập số lượng, lỗi hiện ngay bên dưới.
class AmountLine extends StatelessWidget {
  const AmountLine(this.editor, {super.key, required this.label, required this.onChanged, this.onUnit, this.error});

  final AmountEditor editor;
  final String label;

  /// Gọi sau khi số đổi, để vẽ lại.
  final VoidCallback onChanged;
  final VoidCallback? onUnit;
  final String? error;

  void _set(double q) {
    editor.setQuantity(q);
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final q = editor.quantity;
    final less = q == null ? null : editor.unit.down(q);
    final message = error ?? (editor.controller.text.isEmpty ? null : editor.error);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingLine(
          label: label,
          child: AmountField(
            controller: editor.controller,
            unit: editor.unit.name,
            hasError: message != null,
            onChanged: (_) {
              editor.typed();
              onChanged();
            },
            onUnit: onUnit,
            onMinus: less == null ? null : () => _set(less),
            onPlus: () => _set(editor.unit.up(q ?? 0)),
          ),
        ),
        if (message != null) FieldError(message),
      ],
    );
  }
}

/// Số lượng và hàng nút chọn đơn vị, dùng trong các bảng sửa một dòng.
class AmountFields extends StatelessWidget {
  const AmountFields(this.editor, {super.key, required this.onChanged, this.error, this.keepUnitId});

  final AmountEditor editor;
  final VoidCallback onChanged;
  final String? error;

  /// Đơn vị đang dùng, vẫn chọn được dù đã bị ẩn.
  final int? keepUnitId;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AmountLine(editor, label: 'Số lượng', error: error, onChanged: onChanged),
      const SizedBox(height: 12),
      ChoiceGroup<int>(
        label: 'Đơn vị',
        options: {for (final u in editor.catalog.units) if (!u.hidden || u.id == keepUnitId) u.id: u.name},
        selected: editor.unitId,
        onChanged: (id) {
          editor.setUnit(id);
          onChanged();
        },
      ),
    ],
  );
}
