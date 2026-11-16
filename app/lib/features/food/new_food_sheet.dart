import 'package:material_ui/material_ui.dart';

import '../../data/home_store.dart';
import '../../ui/buttons.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/tokens.dart';

/// Thêm một món riêng của nhà ngay lúc đang chọn món (BR-14).
class NewFoodSheet extends StatefulWidget {
  const NewFoodSheet({super.key, required this.store, required this.name, this.categoryId});

  final HomeStore store;
  final String name;

  /// Loại đang xem lúc bấm thêm, nếu có.
  final int? categoryId;

  @override
  State<NewFoodSheet> createState() => _NewFoodSheetState();
}

class _NewFoodSheetState extends State<NewFoodSheet> with FormSubmit {
  late int? _categoryId = widget.categoryId;
  late int? _unitId = widget.store.fridge!.catalog.units.where((u) => u.isBase && !u.hidden).firstOrNull?.id;

  // Không chọn sẵn loại: loại quyết định số ngày bảo quản, để nhầm thì hạn gợi ý sai.
  Future<void> _save() => submit({'categoryId': _categoryId == null ? 'Chọn loại để app gợi ý hạn dùng' : null, 'unitId': _unitId == null ? 'Chọn đơn vị' : null, 'name': null}, () async {
    final added = await widget.store.addFood(widget.name, _categoryId!, _unitId!);
    if (mounted) Navigator.of(context).pop(added);
  });

  @override
  Widget build(BuildContext context) {
    final c = widget.store.fridge!.catalog;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...formErrorBox,
        Text('Chỉ nhà mình thấy món này.', style: AppText.small),
        if (errors['name'] case final e?) FieldError(e),
        const SizedBox(height: 16),
        ChoiceGroup<int>(
          label: 'Loại',
          options: {for (final x in c.categories) if (!x.hidden) x.id: x.name},
          selected: _categoryId,
          error: errors['categoryId'],
          onChanged: (id) {
            clearError('categoryId');
            setState(() => _categoryId = id);
          },
        ),
        const SizedBox(height: 18),
        ChoiceGroup<int>(
          label: 'Đơn vị',
          options: {for (final u in c.units) if (!u.hidden) u.id: u.name},
          selected: _unitId,
          error: errors['unitId'],
          onChanged: (id) {
            clearError('unitId');
            setState(() => _unitId = id);
          },
        ),
        const SizedBox(height: 20),
        PrimaryButton('Thêm món này', busy: busy, onPressed: _save),
      ],
    );
  }
}
