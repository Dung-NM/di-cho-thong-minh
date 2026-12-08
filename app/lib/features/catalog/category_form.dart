import 'package:material_ui/material_ui.dart';

import '../../data/catalog.dart';
import '../../ui/buttons.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/tokens.dart';
import 'entry_actions.dart';
import 'shelf_life_editor.dart';
import 'tip_field.dart';

class CategoryForm extends StatefulWidget {
  const CategoryForm({super.key, required this.admin, this.category});

  final CatalogAdmin admin;
  final Category? category;

  @override
  State<CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<CategoryForm> with FormSubmit, CatalogForm {
  late final _name = TextEditingController(text: widget.category?.name);
  late final _tip = TextEditingController(text: widget.category?.tip);
  late ShelfLife _life = widget.category?.shelfLife ?? const ShelfLife();

  @override
  CatalogAdmin get admin => widget.admin;

  @override
  void dispose() {
    _name.dispose();
    _tip.dispose();
    super.dispose();
  }

  Future<void> _save() => perform(
    {'name': checkFilled(_name.text, 'Nhập tên loại')},
    () => admin.save('categories', widget.category?.id, {'name': _name.text, ..._life.toJson(), 'tip': _tip.text}),
    'Đã lưu ${_name.text.trim()}',
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ...formErrorBox,
      LabeledField(
        label: 'Tên loại',
        controller: _name,
        error: errors['name'],
        textInputAction: TextInputAction.done,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => clearError('name'),
      ),
      const SizedBox(height: 16),
      Text('Số ngày để app gợi ý hạn dùng khi cất vào tủ.', style: AppText.small),
      const SizedBox(height: 8),
      ShelfLifeEditor(value: _life, onChanged: (v) => setState(() => _life = v)),
      const SizedBox(height: 16),
      TipField(_tip, error: errors['tip'], onChanged: () => clearError('tip')),
      const SizedBox(height: 16),
      PrimaryButton('Lưu', busy: busy, onPressed: _save),
      if (widget.category case final c?) ...actionsFor(c, 'loại'),
    ],
  );
}
