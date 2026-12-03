import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/home_store.dart';
import '../../data/request_id.dart';
import '../../data/shopping.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/form.dart';
import '../../ui/panels.dart';

/// Chọn danh sách mua đang mở, hoặc tạo danh sách mới, rồi thêm [lines] vào. Trả về tên danh sách.
class ChooseListSheet extends StatefulWidget {
  const ChooseListSheet({super.key, required this.store, required this.newName, required this.day, required this.lines});

  final HomeStore store;
  final String newName;

  /// Ngày mua của danh sách mới.
  final DateTime day;
  final List<({int foodId, double quantity, int unitId})> lines;

  @override
  State<ChooseListSheet> createState() => _ChooseListSheetState();
}

class _ChooseListSheetState extends State<ChooseListSheet> with FormSubmit {
  final _create = RequestKey(), _add = RequestKey();

  HomeStore get _store => widget.store;

  /// [list] null là danh sách mới. Gửi lại sau khi mất mạng không tạo thêm danh sách hay cộng hai lần.
  Future<void> _choose(ShoppingList? list) => submit({}, () async {
    final id = list?.id ?? await _store.createList(widget.newName, widget.day, widget.day, _create.of(widget.newName));
    await _store.addToList(id, widget.lines, _add.of((id, '${widget.lines}')));
    close(list?.name ?? widget.newName);
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ...formErrorBox,
      if (_store.lists.where((l) => l.status.isOpen).toList() case final open when open.isNotEmpty) ...[
        Panel(children: [for (final l in open) ListRow(title: l.name, subtitle: '${l.status.label} · ${l.items.length} món', showChevron: true, onTap: busy ? null : () => _choose(l))]),
        const SizedBox(height: 12),
      ],
      SecondaryButton('Danh sách mới', icon: LucideIcons.plus, onPressed: busy ? null : () => _choose(null)),
    ],
  );
}
