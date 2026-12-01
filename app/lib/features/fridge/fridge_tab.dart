import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/catalog.dart';
import '../../data/dates.dart';
import '../../data/fridge.dart';
import '../../data/home_store.dart';
import '../../data/meals.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/food_art.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../../ui/states.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import '../food/food_tile.dart';
import '../food/pick_page.dart';
import '../outcome.dart';
import '../store_status.dart';
import 'filter_sheet.dart';
import 'item_page.dart';
import 'leftover_page.dart';
import 'quick_check_page.dart';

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

  /// Mở một màn của tủ rồi báo việc vừa làm.
  Future<void> _open(Widget page) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final done = await Navigator.of(context).push<Outcome>(MaterialPageRoute(builder: (_) => page));
    if (done != null && mounted) reportOutcome(context, done);
  }

  void _openFilter(Fridge fridge) {
    FocusManager.instance.primaryFocus?.unfocus();
    showAppSheet<void>(
      context,
      title: 'Lọc đồ trong tủ',
      child: FilterSheet(filter: _filter, catalog: fridge.catalog, count: (f) => f.apply(fridge, widget.today, widget.warnDays).values.fold(f.cooked(fridge, widget.today, widget.warnDays).length, (n, g) => n + g.length), onClear: _clearFilter),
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
                child: fridge.items.isEmpty && fridge.leftovers.isEmpty && _store.waiting == 0 ? _empty() : _list(fridge),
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
    final groups = filter.apply(fridge, widget.today, widget.warnDays), cooked = filter.cooked(fridge, widget.today, widget.warnDays);
    final nothing = groups.isEmpty && cooked.isEmpty;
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
                if (_fromReminder && !nothing) ...[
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
                    if (fridge.items.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      AppIconButton(icon: LucideIcons.listChecks, label: 'Kiểm tra tủ', bordered: true, onPressed: () => _open(QuickCheckPage(store: _store, today: widget.today))),
                    ],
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
        if (cooked.isNotEmpty) ...[
          _heading('Món đã nấu (${cooked.length})', AppColors.ink),
          SliverPanel(count: cooked.length, itemBuilder: (_, i) => _cookedRow(cooked[i])),
        ],
        for (final MapEntry(key: group, value: items) in groups.entries) ...[
          _heading('${group.label} (${items.length})', _colorOf(group)),
          SliverPanel(count: items.length, itemBuilder: (_, i) => _row(fridge, group, items[i])),
        ],
        if (nothing && (fridge.items.isNotEmpty || fridge.leftovers.isNotEmpty)) SliverToBoxAdapter(child: _nothing()),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _heading(String text, Color color) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Semantics(header: true, child: Text(text, style: AppText.section.copyWith(color: color))),
    ),
  );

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
    return ListRow(
      leading: CatalogTile(fridge.catalog, food),
      title: food.name,
      detail: _where(i.place, i.expiresOn, i.estimated, group),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 130),
        child: Text('${formatNumber(i.quantity)} ${fridge.unitOf(i).name}', textAlign: TextAlign.end, style: AppText.rowTitle),
      ),
      onTap: () => _open(ItemPage(store: _store, item: i, today: widget.today)),
    );
  }

  Widget _cookedRow(Leftover l) => ListRow(
    leading: FoodTile(dishArt(l.name) ?? 'r_new', tint: AppColors.neutral),
    title: l.name,
    detail: _where(l.place, l.expiresOn, l.estimated, Freshness.of(l.expiresOn, widget.today, widget.warnDays)),
    trailing: Text('${l.servings} phần', style: AppText.rowTitle),
    onTap: () => _open(LeftoverPage(store: _store, item: l, today: widget.today)),
  );

  Widget _where(Place place, DateTime? expiresOn, bool estimated, Freshness group) => Wrap(
    spacing: 8,
    children: [
      Text(place.label, style: AppText.small),
      if (expiresOn != null) ...[
        Text(
          expiryText(expiresOn, widget.today),
          style: group == Freshness.expired || group == Freshness.expiring ? AppText.small.copyWith(color: _colorOf(group), fontWeight: FontWeight.w600) : AppText.small,
        ),
        if (estimated) Text('ước tính', style: AppText.small),
      ],
    ],
  );

  static Color _colorOf(Freshness group) => switch (group) {
    Freshness.expired => AppColors.danger,
    Freshness.expiring => AppColors.warning,
    _ => AppColors.ink,
  };
}
