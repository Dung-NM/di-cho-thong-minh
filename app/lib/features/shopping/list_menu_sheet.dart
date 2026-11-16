import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/home_store.dart';
import '../../data/shopping.dart';
import '../../ui/buttons.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/tokens.dart';

enum ListMenuChoice { renamed, delete, cancel }

/// Đổi tên, xóa hoặc hủy danh sách.
class ListMenuSheet extends StatefulWidget {
  const ListMenuSheet({super.key, required this.store, required this.list});

  final HomeStore store;
  final ShoppingList list;

  @override
  State<ListMenuSheet> createState() => _ListMenuSheetState();
}

class _ListMenuSheetState extends State<ListMenuSheet> with FormSubmit {
  late final _name = TextEditingController(text: widget.list.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _close(ListMenuChoice choice) => Navigator.of(context).pop(choice);

  Future<void> _rename() => submit({'name': checkFilled(_name.text, 'Nhập tên danh sách')}, () async {
    await widget.store.renameList(widget.list.id, _name.text);
    if (mounted) _close(ListMenuChoice.renamed);
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ...formErrorBox,
      LabeledField(
        label: 'Tên danh sách',
        controller: _name,
        error: errors['name'],
        textInputAction: TextInputAction.done,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => clearError('name'),
        onSubmitted: (_) => _rename(),
      ),
      const SizedBox(height: 16),
      PrimaryButton('Lưu tên', busy: busy, onPressed: _rename),
      const SizedBox(height: 8),
      SecondaryButton('Hủy danh sách', icon: LucideIcons.x, color: AppColors.danger, onPressed: busy ? null : () => _close(ListMenuChoice.cancel)),
      if (widget.list.status == ListStatus.draft) ...[
        const SizedBox(height: 8),
        SecondaryButton('Xóa danh sách', icon: LucideIcons.trash2, color: AppColors.danger, onPressed: busy ? null : () => _close(ListMenuChoice.delete)),
      ],
    ],
  );
}
