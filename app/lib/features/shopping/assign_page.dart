import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/catalog.dart';
import '../../data/home_store.dart';
import '../../data/shopping.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/panels.dart';
import '../../ui/tokens.dart';
import '../food/food_tile.dart';

/// Chủ hộ chọn một người rồi chạm vào các món người đó mua. Trả về true khi đã lưu.
class AssignPage extends StatefulWidget {
  const AssignPage({super.key, required this.store, required this.list});

  final HomeStore store;
  final ShoppingList list;

  @override
  State<AssignPage> createState() => _AssignPageState();
}

class _AssignPageState extends State<AssignPage> with FormSubmit {
  HomeStore get _store => widget.store;

  // Giữ riêng để người khác vừa sửa danh sách thì màn này không nhảy lung tung.
  late final Catalog _catalog = _store.fridge!.catalog;
  late final _people = {for (final e in _store.eaters) e.userId: e.userId == _store.myId ? 'Tôi' : e.name};
  late final _items = [for (final i in widget.list.items) if (i.bought == null) i];
  late final _to = {for (final i in _items) i.id: _people.containsKey(i.assignedTo) ? i.assignedTo : null};
  late int _who = _people.keys.firstWhere((id) => id != _store.myId, orElse: () => _people.keys.first);

  Map<int, int?> get _changes => {for (final i in _items) if (_to[i.id] != i.assignedTo) i.id: _to[i.id]};

  Future<void> _save() async {
    if (_changes.isEmpty) return close();
    await submit({}, () async {
      await _store.assign(widget.list.id, _changes);
      close(true);
    });
  }

  @override
  Widget build(BuildContext context) => FormPage(
    title: 'Chia việc mua',
    subtitle: widget.list.name,
    action: PrimaryButton('Lưu', busy: busy, onPressed: _save),
    children: [
      ...formErrorBox,
      ChoiceGroup<int>(label: 'Giao cho', options: _people, selected: _who, onChanged: (id) => setState(() => _who = id)),
      const SizedBox(height: 8),
      Text('Chạm vào món để giao, chạm lần nữa để thôi giao.', style: AppText.small),
      for (final category in _catalog.categories)
        if ([for (final i in _items) if (_catalog.foodOf(i.foodId).categoryId == category.id) i] case final items when items.isNotEmpty) ...[
          const SizedBox(height: 12),
          _header(category, items),
          Panel(children: [for (final i in items) _row(i)]),
        ],
    ],
  );

  Widget _header(Category category, List<ShoppingItem> items) {
    final all = items.every((i) => _to[i.id] == _who);
    return Row(
      children: [
        Expanded(child: Semantics(header: true, child: Text(category.name, style: AppText.section))),
        if (items.length > 1)
          LinkButton(
            all ? 'Bỏ cả loại' : 'Cả loại',
            semanticLabel: '${all ? 'Thôi giao' : 'Giao'} cả loại ${category.name}',
            onPressed: () => setState(() {
              for (final i in items) {
                _to[i.id] = all ? null : _who;
              }
            }),
          )
        else
          const SizedBox(height: kMinTouch),
      ],
    );
  }

  Widget _row(ShoppingItem i) {
    final food = _catalog.foodOf(i.foodId), mine = _to[i.id] == _who, name = _people[_to[i.id]];
    return Semantics(
      selected: mine,
      child: ListRow(
        leading: CatalogTile(_catalog, food),
        title: food.name,
        subtitle: '${formatNumber(i.quantity)} ${_catalog.unitOf(i.unitId).name}',
        selected: mine,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(name ?? 'Chưa giao', style: AppText.small.copyWith(color: mine ? AppColors.ink : null, fontWeight: mine ? FontWeight.w600 : null)),
            if (mine) ...[const SizedBox(width: 6), const Icon(LucideIcons.check, size: 18, color: AppColors.green)],
          ],
        ),
        onTap: () => setState(() => _to[i.id] = mine ? null : _who),
      ),
    );
  }
}
