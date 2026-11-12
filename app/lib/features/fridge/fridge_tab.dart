import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/catalog.dart';
import '../../data/fridge.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../../ui/states.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import 'filter_sheet.dart';
import 'food_tile.dart';
import 'item_page.dart';
import 'store_page.dart';

class FridgeTab extends StatefulWidget {
  const FridgeTab({super.key, required this.store, required this.today, required this.warnDays, required this.onRefresh});

  final FridgeStore store;
  final DateTime today;

  /// Còn chừng này ngày trở xuống là sắp hết hạn (BR-04).
  final int warnDays;
  final Future<void> Function() onRefresh;

  @override
  State<FridgeTab> createState() => _FridgeTabState();
}

class _FridgeTabState extends State<FridgeTab> {
  final _query = TextEditingController();
  final _filter = ValueNotifier(const FridgeFilter());

  FridgeStore get _store => widget.store;

  @override
  void dispose() {
    _query.dispose();
    _filter.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      await widget.onRefresh();
    } on ApiException catch (e) {
      if (mounted && _store.fridge != null) showToast(context, e.message);
    }
  }

  Future<void> _openStore() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final done = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => StorePage(store: _store, today: widget.today)));
    if (done != null && mounted) showToast(context, done);
  }

  Future<void> _openItem(FridgeItem item) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final done = await Navigator.of(context).push<ItemDone>(MaterialPageRoute(builder: (_) => ItemPage(store: _store, item: item, today: widget.today)));
    if (done == null || !mounted) return;
    showToast(context, done.message, onUndo: done.undoId == null ? null : () => _undo(done.undoId!, done.name));
  }

  Future<void> _undo(int undoId, String name) async {
    try {
      await _store.undo(undoId);
      if (mounted) showToast(context, 'Đã đưa $name trở lại tủ');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, onUndo: e.offline ? () => _undo(undoId, name) : null, undoLabel: 'Thử lại');
    }
  }

  void _openFilter(Fridge fridge) {
    FocusManager.instance.primaryFocus?.unfocus();
    showAppSheet<void>(
      context,
      title: 'Lọc đồ trong tủ',
      child: FilterSheet(filter: _filter, catalog: fridge.catalog, count: (f) => f.apply(fridge, widget.today, widget.warnDays).values.fold(0, (n, g) => n + g.length), onClear: _clearFilter),
    );
  }

  void _clearFilter() {
    _query.clear();
    _filter.value = const FridgeFilter();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_store, _filter]),
    builder: (context, _) {
      final fridge = _store.fridge;
      return TabPage(
        title: 'Tủ lạnh',
        body: fridge != null
            ? RefreshIndicator(
                color: AppColors.green,
                onRefresh: _refresh,
                child: fridge.items.isEmpty ? _empty() : _list(fridge),
              )
            : _store.error != null
            ? EmptyState(icon: LucideIcons.wifiOff, title: 'Chưa tải được tủ lạnh', message: _store.error!)
            : Center(child: Semantics(label: 'Đang tải', child: const CircularProgressIndicator(color: AppColors.green))),
        action: fridge != null
            ? PrimaryButton('Cất đồ vào tủ', icon: LucideIcons.plus, onPressed: _openStore)
            : _store.error != null
            ? PrimaryButton('Thử lại', icon: LucideIcons.refreshCw, onPressed: _store.loadQuietly)
            : null,
      );
    },
  );

  Widget _empty() => const EmptyState(
    art: ['sua', 'thitbo', 'carot'],
    title: 'Tủ chưa có gì',
    message: 'Món mua xong sẽ tự vào đây. Đồ đang có sẵn thì cất vào một lần cho\u00A0đủ.',
  );

  Widget _list(Fridge fridge) {
    final filter = _filter.value;
    final groups = filter.apply(fridge, widget.today, widget.warnDays);
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              children: [
                if (_store.error != null) ...[
                  const NoteBox(icon: LucideIcons.wifiOff, text: 'Chưa kết nối được máy chủ. Đây là đồ tải từ lần trước.'),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    Expanded(
                      child: SearchField(hint: 'Tìm trong tủ', controller: _query, onChanged: (t) => _filter.value = _filter.value.withText(t)),
                    ),
                    const SizedBox(width: 8),
                    AppIconButton(
                      icon: LucideIcons.slidersHorizontal,
                      label: filter.sheetActive ? 'Lọc, đang bật' : 'Lọc',
                      bordered: true,
                      background: filter.sheetActive ? AppColors.sunSoft : null,
                      onPressed: () => _openFilter(fridge),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: ChoiceRow<Place?>(
            options: {null: 'Tất cả', for (final p in Place.values) p: p.label},
            isSelected: (p) => p == filter.place,
            onChanged: (p) => _filter.value = _filter.value.withPlace(p),
          ),
        ),
        for (final MapEntry(key: group, value: items) in groups.entries) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
              child: Semantics(
                header: true,
                child: Text('${group.label} (${items.length})', style: AppText.section.copyWith(color: _colorOf(group))),
              ),
            ),
          ),
          SliverPanel(count: items.length, itemBuilder: (_, i) => _row(fridge, group, items[i])),
        ],
        if (groups.isEmpty) SliverToBoxAdapter(child: _nothing()),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _nothing() => Padding(
    padding: const EdgeInsets.fromLTRB(32, 48, 32, 0),
    child: Column(
      children: [
        Text('Không tìm thấy món nào', textAlign: TextAlign.center, style: AppText.sheetTitle),
        const SizedBox(height: 12),
        Text('Thử tên khác hoặc bỏ bớt bộ lọc.', textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.muted)),
        const SizedBox(height: 8),
        LinkButton('Bỏ hết bộ lọc', onPressed: _clearFilter),
      ],
    ),
  );

  Widget _row(Fridge fridge, Freshness group, FridgeItem i) {
    final food = fridge.catalog.foodOf(i.foodId);
    final urgent = group == Freshness.expired || group == Freshness.expiring;
    return ListRow(
      leading: CatalogTile(fridge.catalog, food),
      title: food.name,
      detail: Wrap(
        spacing: 8,
        children: [
          Text(i.place.label, style: AppText.small),
          if (i.expiresOn case final day?) ...[
            Text(expiryText(day, widget.today), style: urgent ? AppText.small.copyWith(color: _colorOf(group), fontWeight: FontWeight.w600) : AppText.small),
            if (i.estimated) Text('ước tính', style: AppText.small),
          ],
        ],
      ),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 130),
        child: Text('${formatNumber(i.quantity)} ${fridge.unitOf(i).name}', textAlign: TextAlign.end, style: AppText.rowTitle),
      ),
      onTap: () => _openItem(i),
    );
  }

  static Color _colorOf(Freshness group) => switch (group) {
    Freshness.expired => AppColors.danger,
    Freshness.expiring => AppColors.warning,
    _ => AppColors.ink,
  };
}
