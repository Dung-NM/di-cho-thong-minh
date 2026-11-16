import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/home_store.dart';
import '../../data/shopping.dart';
import '../../ui/buttons.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/tokens.dart';
import '../food/amount_editor.dart';

/// Sửa số lượng cần mua của một món, hoặc bỏ nó khỏi danh sách. Trả về true khi người dùng chọn bỏ.
class LineSheet extends StatefulWidget {
  const LineSheet({super.key, required this.store, required this.listId, required this.item});

  final HomeStore store;
  final int listId;
  final ShoppingItem item;

  @override
  State<LineSheet> createState() => _LineSheetState();
}

class _LineSheetState extends State<LineSheet> with FormSubmit {
  late ShoppingItem _item = widget.item;
  late final _catalog = widget.store.fridge!.catalog;
  late final _amount = AmountEditor(_catalog, _catalog.foodOf(_item.foodId), _item.quantity, _item.unitId);

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() => submit({'quantity': _amount.error}, () async {
    try {
      await widget.store.updateLine(widget.listId, _item, _amount.quantity!, _amount.unitId);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      // Người khác vừa sửa: hiện số mới để xem lại.
      final now = widget.store.listOf(widget.listId)?.items.where((i) => i.id == _item.id).firstOrNull;
      if (mounted && e.code == 'changed' && now != null) {
        _item = now;
        _amount.reset(now.quantity, now.unitId);
      }
      rethrow;
    }
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ...formErrorBox,
      AmountLine(_amount, label: 'Số lượng', error: errors['quantity'], onChanged: () => setState(() => errors = const {})),
      const SizedBox(height: 12),
      ChoiceGroup<int>(
        label: 'Đơn vị',
        options: {for (final u in _catalog.units) if (!u.hidden || u.id == _item.unitId) u.id: u.name},
        selected: _amount.unitId,
        onChanged: (id) => setState(() => _amount.setUnit(id)),
      ),
      const SizedBox(height: 20),
      PrimaryButton('Lưu', busy: busy, onPressed: _save),
      const SizedBox(height: 8),
      SecondaryButton('Bỏ khỏi danh sách', icon: LucideIcons.trash2, color: AppColors.danger, onPressed: busy ? null : () => Navigator.of(context).pop(true)),
    ],
  );
}
