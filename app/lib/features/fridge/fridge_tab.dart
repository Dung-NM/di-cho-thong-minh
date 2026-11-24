import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/catalog.dart';
import '../../data/dates.dart';
import '../../data/fridge.dart';
import '../../data/home_store.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../../ui/states.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import '../food/food_tile.dart';
import '../food/pick_page.dart';
import '../store_status.dart';
import 'filter_sheet.dart';
import 'item_page.dart';

class FridgeTab extends StatefulWidget {
  const FridgeTab({super.key, required this.store, required this.today, required this.warnDays, required this.onRefresh});

  final HomeStore store;
  final DateTime today;

  /// Còn chừng này ngày trở xuống là sắp hết hạn (BR-04).
  final int warnDays;
  final Future<void> Function() onRefresh;

  @override
  State<FridgeTab> createState() => FridgeTabState();
}

class FridgeTabState extends State<FridgeTab> {
  final _query = TextEditingController();
  final _filter = ValueNotifier(const FridgeFilter());

  /// Chỉ các món sắp hết hạn, mở từ thông báo.
  static const _reminded = FridgeFilter(freshness: Freshness.expiring);

  /// Người dùng tới từ thông báo và chưa đổi bộ lọc.
  bool get _fromReminder => identical(_filter.value, _reminded);

  void showExpiring() {
    FocusManager.instance.primaryFocus?.unfocus();
    _query.clear();
    _filter.value = _reminded;
  }

  HomeStore get _store => widget.store;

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
    final done = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => _picker()));
    if (done != null && mounted) showToast(context, done);
  }

  Widget _picker() => PickPage(
    store: _store,
    title: 'Cất đồ vào tủ',
    action: (n) => 'Cất $n món vào tủ',
    unsaved: (n) => 'Bạn đã chọn $n món mà chưa cất vào tủ.',
    hint: (food, start) {
      final life = _store.fridge!.catalog.shelfLifeOf(food);
      final expiry = estimateExpiry(life, start.place, widget.today);
      final hint = expiry != null
          ? 'hạn ${dateNear(expiry, widget.today)} ước tính'
          : life.needsExpiry
          ? 'chưa có gợi ý hạn'
          : 'không cần hạn';
      return '${start.place.label} · $hint';
    },
    save: _store.store,
    done: (n) => 'Đã cất $n món vào tủ',
  );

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
                child: fridge.items.isEmpty && _store.waiting == 0 ? _empty() : _list(fridge),
              )
            : NothingYet(_store, what: 'tủ lạnh'),
        action: fridge != null ? PrimaryButton('Cất đồ vào tủ', icon: LucideIcons.plus, onPressed: _openStore) : NothingYet.retryButton(_store),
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
                ...storeNotes(_store, offline: 'Chưa kết nối được máy chủ. Đây là đồ tải từ lần trước.${_store.waiting == 0 ? '' : ' ${_store.waiting} món vừa đánh dấu ở danh sách mua sẽ vào tủ khi có mạng.'}'),
                if (_fromReminder && groups.isNotEmpty) ...[
                  NoteBox(
                    icon: LucideIcons.bell,
                    text: 'Đây là các món sắp hết hạn. Chạm vào món để đổi hạn hoặc lấy ra.',
                    action: LinkButton('Xem cả tủ', onPressed: _clearFilter),
                  ),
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
        if (groups.isEmpty && fridge.items.isNotEmpty) SliverToBoxAdapter(child: _nothing()),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _nothing() => Padding(
    padding: const EdgeInsets.fromLTRB(32, 48, 32, 0),
    child: Column(
      children: [
        Text(_fromReminder ? 'Không còn món nào sắp hết hạn' : 'Không tìm thấy món nào', textAlign: TextAlign.center, style: AppText.sheetTitle),
        const SizedBox(height: 12),
        if (!_fromReminder) ...[
          Text('Thử tên khác hoặc bỏ bớt bộ lọc.', textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.muted)),
          const SizedBox(height: 8),
        ],
        LinkButton(_fromReminder ? 'Xem cả tủ' : 'Bỏ hết bộ lọc', onPressed: _clearFilter),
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
