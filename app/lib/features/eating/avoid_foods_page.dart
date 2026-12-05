import 'package:material_ui/material_ui.dart';

import '../../data/home_store.dart';
import '../../ui/buttons.dart';
import '../../ui/headers.dart';
import '../../ui/inputs.dart';
import '../../ui/panels.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import '../food/food_tile.dart';

/// Chọn những món không ăn. Trả về tập mã đã chọn.
class AvoidFoodsPage extends StatefulWidget {
  const AvoidFoodsPage({super.key, required this.store, required this.selected});

  final HomeStore store;
  final Set<int> selected;

  @override
  State<AvoidFoodsPage> createState() => _AvoidFoodsPageState();
}

class _AvoidFoodsPageState extends State<AvoidFoodsPage> {
  final _query = TextEditingController();
  late final _chosen = {...widget.selected};

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = widget.store.fridge!.catalog, text = _query.text.trim();
    final foods = [for (final f in text.isEmpty ? catalog.foods : catalog.search(text)) if (!f.hidden) f];
    return ActionPage(
      header: const PageHeader('Món không ăn'),
      action: PrimaryButton(_chosen.isEmpty ? 'Không có món nào' : 'Chọn ${_chosen.length} món', onPressed: () => Navigator.of(context).pop(_chosen)),
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 14), child: SearchField(hint: 'Tìm món', controller: _query, onChanged: (_) => setState(() {})))),
          if (foods.isEmpty) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(32, 24, 32, 0), child: Text('Không có “$text”', textAlign: TextAlign.center, style: AppText.sheetTitle))),
          if (foods.isNotEmpty)
            SliverPanel(
              count: foods.length,
              itemBuilder: (_, i) {
                final f = foods[i], on = _chosen.contains(f.id);
                return Semantics(
                  checked: on,
                  child: ListRow(leading: CatalogTile(catalog, f), title: f.name, selected: on, trailing: CheckBox(on), onTap: () => setState(() => on ? _chosen.remove(f.id) : _chosen.add(f.id))),
                );
              },
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}
