import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/catalog.dart';
import '../../data/home_store.dart';
import '../../data/request_id.dart';
import '../../data/shopping.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/food_art.dart';
import '../../ui/headers.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../../ui/states.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import '../food/food_tile.dart';
import '../food/pick_page.dart';
import '../store_status.dart';
import 'assign_page.dart';
import 'buy_sheet.dart';
import 'line_sheet.dart';
import 'list_menu_sheet.dart';

/// Kết quả khi màn này tự đóng: câu báo, và danh sách có vừa bị xóa không để còn hoàn tác.
typedef ListClosed = ({String message, bool deleted});

/// Lọc theo người được giao mua.
enum _Share {
  all('Tất cả'),
  mine('Phần của tôi'),
  free('Chưa giao');

  const _Share(this.label);

  final String label;
}

/// Một danh sách mua: soạn khi là nháp, đánh dấu khi đang mua, chỉ xem khi đã đóng (BR-07).
class ListPage extends StatefulWidget {
  const ListPage({super.key, required this.store, required this.listId, required this.today, this.adding = false, this.notice});

  final HomeStore store;
  final int listId;

  /// Màn này có thể mở từ hôm trước rồi hôm sau mới đi chợ, nên ngày phải chạy theo.
  final ValueListenable<DateTime> today;

  /// Mở luôn màn chọn món, cho danh sách vừa tạo.
  final bool adding;

  /// Câu báo hiện ngay khi mở.
  final String? notice;

  @override
  State<ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<ListPage> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  /// Bản gần nhất, để màn vẫn còn nội dung trong lúc đang trượt ra sau khi xóa.
  late ShoppingList? _list = _store.listOf(widget.listId);
  bool _busy = false, _leaving = false;
  bool? _showBought;
  _Share _share = _Share.all;

  /// Món vừa chạm còn đứng yên một chút. Trong lúc đó không nhận chạm nữa, kẻo bấm hai lần liền lại trúng món vừa dồn lên.
  int? _justTicked;
  Timer? _settle;

  HomeStore get _store => widget.store;
  DateTime get _today => widget.today.value;
  Catalog get _catalog => _store.fridge!.catalog;

  @override
  void initState() {
    super.initState();
    if (widget.notice case final text?) WidgetsBinding.instance.addPostFrameCallback((_) => _toast(text));
    if (widget.adding) WidgetsBinding.instance.addPostFrameCallback((_) => _add());
  }

  @override
  void dispose() {
    _settle?.cancel();
    super.dispose();
  }

  void _toast(String message, {VoidCallback? onUndo, String undoLabel = 'Hoàn tác'}) {
    if (mounted) showToastOn(_messenger.currentState!, message, onUndo: onUndo, undoLabel: undoLabel);
  }

  /// Việc cần có mạng: khóa nút trong lúc chờ, không được thì nói lý do.
  Future<bool> _online(Future<void> Function() run) async {
    if (_busy) return false;
    setState(() => _busy = true);
    try {
      await run();
      return true;
    } on ApiException catch (e) {
      _toast(e.message);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _leave(String message, {bool deleted = false}) {
    close((message: message, deleted: deleted));
  }

  // ---------- Thêm, sửa món ----------

  Future<void> _add() async {
    final id = widget.listId;
    final done = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => PickPage(
          store: _store,
          title: 'Thêm món',
          action: (n) => 'Thêm $n món',
          unsaved: (n) => 'Bạn đã chọn $n món mà chưa thêm vào danh sách.',
          hint: (food, start) {
            final notes = [if (_store.listOf(id)?.hasWaiting(food.id) ?? false) 'Đã ghi', ?_store.fridge!.stockText(food, _today)];
            if (notes.isNotEmpty) return notes.join(' · ');
            return _store.fridge!.last.containsKey(food.id) ? 'Lần trước ${formatNumber(start.quantity)} ${_catalog.unitOf(start.unitId).name}' : null;
          },
          save: (picks, requestId) => _store.addToList(id, [for (final MapEntry(:key, :value) in picks.entries) (foodId: key, quantity: value.quantity, unitId: value.unitId)], requestId),
          done: (n) => 'Đã thêm $n món',
        ),
      ),
    );
    if (done != null) _toast(done);
  }

  Future<void> _editLine(ShoppingItem item) async {
    final removing = await showAppSheet<bool>(context, title: _nameOf(item), child: LineSheet(store: _store, listId: widget.listId, item: item));
    if (removing == true) await _removeLine(item);
  }

  Future<void> _removeLine(ShoppingItem item) async {
    final name = _nameOf(item);
    if (!await _online(() => _store.removeLine(widget.listId, item))) return;
    final requestId = newRequestId();
    _toast('Đã bỏ $name', onUndo: () => _online(() => _store.addToList(widget.listId, [(foodId: item.foodId, quantity: item.quantity, unitId: item.unitId)], requestId)));
  }

  // ---------- Đánh dấu ----------

  void _tick(ShoppingItem item) {
    if (_settle?.isActive ?? false) return;
    if (item.bought != null) return _unbuy(item);
    setState(() => _justTicked = item.id);
    _settle = Timer(const Duration(milliseconds: 450), () => setState(() => _justTicked = null));
    final purchase = _store.usualPurchase(item, _today);
    _store.buy(item, purchase, _today);
    _toast('Đã mua ${_nameOf(item)}, cất vào ${purchase.place!.label}', undoLabel: 'Sửa', onUndo: () => _openBuy(item.id));
  }

  void _unbuy(ShoppingItem item) {
    _store.unbuy(item, _today);
    _toast('Đã bỏ đánh dấu ${_nameOf(item)}');
  }

  ShoppingItem? _now(int itemId) => _store.listOf(widget.listId)?.items.where((i) => i.id == itemId).firstOrNull;

  Future<void> _openBuy(int itemId) async {
    final item = _now(itemId);
    if (item == null || !mounted) return;
    final done = await showAppSheet<BuyResult>(context, title: _nameOf(item), child: BuySheet(store: _store, item: item, today: _today));
    // Trong lúc bảng mở, người khác có thể đã đánh dấu hoặc đóng danh sách.
    final now = _now(itemId);
    if (done == null || !mounted) return;
    if (now == null || _store.listOf(widget.listId)?.status != ListStatus.shopping || (now.bought == null) != (item.bought == null)) return _toast('Món này vừa được đổi ở máy khác, bạn xem lại nhé.');
    switch (done.choice) {
      case BuyChoice.remove:
        await _removeLine(now);
      case BuyChoice.unbuy:
        _unbuy(now);
      case BuyChoice.save when now.bought == null:
        _store.buy(now, done.purchase!, _today);
        _toast('Đã cất ${_nameOf(now)} vào ${done.purchase!.place!.label}');
      case BuyChoice.save:
        _store.editPurchase(now, done.purchase!, _today);
        _toast('Đã lưu ${_nameOf(now)}');
    }
  }

  // ---------- Trạng thái ----------

  Future<void> _start() async {
    if (await _online(() => _store.setStatus(widget.listId, ListStatus.shopping))) _toast('Chạm vào vòng tròn khi mua xong món');
  }

  Future<void> _finish(ShoppingList list) async {
    final left = list.items.length - list.boughtCount;
    if (left > 0) {
      final yes = await confirmSheet(
        context,
        title: 'Hoàn thành danh sách?',
        message: 'Còn $left món chưa mua. Hoàn thành rồi thì không sửa được nữa.',
        confirm: 'Hoàn thành',
        cancel: 'Mua tiếp',
      );
      if (!yes || !mounted) return;
    }
    if (await _online(() => _store.setStatus(list.id, ListStatus.done))) _leave('Đã hoàn thành ${list.name}');
  }

  Future<void> _menu(ShoppingList list) async {
    final choice = await showAppSheet<ListMenuChoice>(context, title: 'Sửa danh sách', child: ListMenuSheet(store: _store, list: list));
    if (!mounted) return;
    switch (choice) {
      case ListMenuChoice.renamed:
        _toast('Đã đổi tên');
      case ListMenuChoice.assign:
        final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => AssignPage(store: _store, list: _store.listOf(list.id) ?? list)));
        if (saved == true) _toast('Đã chia việc mua');
      case ListMenuChoice.delete:
        _leaving = true;
        if (await _online(() => _store.deleteList(list.id))) return _leave('Đã xóa ${list.name}', deleted: true);
        _leaving = false;
      case ListMenuChoice.cancel:
        final yes = await confirmSheet(
          context,
          title: 'Hủy danh sách?',
          message: '${list.boughtCount > 0 ? 'Món đã mua vẫn nằm trong tủ. ' : ''}Danh sách đã hủy chỉ xem được.',
          confirm: 'Hủy danh sách',
          cancel: 'Giữ lại',
          danger: true,
        );
        if (yes && mounted && await _online(() => _store.setStatus(list.id, ListStatus.cancelled))) _leave('Đã hủy ${list.name}');
      case null:
    }
  }

  // ---------- Hiện ----------

  String _nameOf(ShoppingItem i) => _catalog.foodOf(i.foodId).name;
  String _amountOf(ShoppingItem i) => '${formatNumber(i.bought?.quantity ?? i.quantity)} ${_catalog.unitOf(i.unitId).name}';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_store, widget.today]),
    builder: (context, _) {
      final now = _store.listOf(widget.listId);
      if (now != null) _list = now;
      final list = _list;
      if (list == null || (now == null && !_leaving)) {
        return const Scaffold(
          body: Column(
            children: [
              PageHeader('Danh sách mua'),
              Expanded(child: EmptyState(art: ['raumuong'], title: 'Danh sách này không còn nữa', message: 'Có người trong nhà vừa xóa danh sách này.')),
            ],
          ),
        );
      }
      final shopping = list.status == ListStatus.shopping;
      return ActionPage(
        messenger: _messenger,
        header: PageHeader(
          list.name,
          subtitle: '${list.span(_today)} · ${list.status.label}',
          trailing: list.status.isOpen ? AppIconButton(icon: LucideIcons.ellipsisVertical, label: 'Tùy chọn danh sách', onPressed: _busy ? null : () => _menu(list)) : null,
          bottom: shopping ? _progress(list) : null,
        ),
        action: _action(list),
        body: list.items.isEmpty && list.status.isOpen && _store.notices.isEmpty
            ? const EmptyState(art: ['raumuong', 'caloc', 'tao'], title: 'Chưa có món nào', message: 'Chọn nhanh từ những món nhà hay mua.')
            : _items(list),
      );
    },
  );

  Widget _progress(ShoppingList list) {
    final all = list.items.length, done = list.boughtCount;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text.rich(TextSpan(text: 'Đã mua ', children: [TextSpan(text: '$done/$all', style: const TextStyle(fontWeight: FontWeight.w700))]), style: AppText.label.copyWith(fontWeight: FontWeight.w400)),
              Text('Còn ${all - done} món', style: AppText.label.copyWith(fontWeight: FontWeight.w400, color: AppColors.muted)),
            ],
          ),
          const SizedBox(height: 8),
          ProgressLine(all == 0 ? 0 : done / all, height: 8),
        ],
      ),
    );
  }

  Widget? _action(ShoppingList list) {
    final add = _busy ? null : _add;
    return switch (list.status) {
      ListStatus.draft when list.items.isEmpty => PrimaryButton('Thêm món', icon: LucideIcons.plus, onPressed: add),
      ListStatus.draft => ButtonPair(secondary: SecondaryButton('Thêm món', icon: LucideIcons.plus, onPressed: add), primary: PrimaryButton('Bắt đầu mua', busy: _busy, onPressed: _start)),
      ListStatus.shopping => ButtonPair(secondary: SecondaryButton('Thêm món', icon: LucideIcons.plus, onPressed: add), primary: PrimaryButton('Hoàn thành', busy: _busy, onPressed: () => _finish(list))),
      _ => null,
    };
  }

  Widget _items(ShoppingList list) {
    final shopping = list.status == ListStatus.shopping;
    bool isDone(ShoppingItem i) => i.bought != null && i.id != _justTicked;
    final all = [for (final i in list.items) if (!isDone(i)) i], done = [for (final i in list.items) if (isDone(i)) i];
    // Chưa giao món nào thì không có gì để lọc.
    final shared = list.status.isOpen && all.any((i) => i.assignedTo != null), share = shared ? _share : _Share.all;
    bool isIn(ShoppingItem i, _Share s) => switch (s) { _Share.all => true, _Share.mine => i.assignedTo == _store.myId, _Share.free => i.assignedTo == null };
    final left = [for (final i in all) if (isIn(i, share)) i];
    final showBought = _showBought ?? !shopping; // đang mua thì thu gọn, xem lại thì mở sẵn
    Widget box(Widget child, [EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 16)]) => SliverToBoxAdapter(child: Padding(padding: padding, child: child));
    return RefreshIndicator(
      color: AppColors.green,
      onRefresh: () => _store.refresh().onError<ApiException>((e, _) => _toast(e.message)),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          const SliverToBoxAdapter(child: SizedBox(height: 14)),
          for (final note in [
            ...storeNotes(_store, offline: shopping ? 'Đang mất mạng. Cứ đánh dấu tiếp, app sẽ gửi khi có mạng.' : 'Chưa kết nối được máy chủ. Đây là danh sách tải từ lần trước.'),
            if (!list.status.isOpen) ...[
              NoteBox(icon: LucideIcons.info, tone: NoteTone.info, text: list.status == ListStatus.done ? 'Danh sách đã hoàn thành, chỉ xem được.' : 'Danh sách đã hủy, chỉ xem được.'),
              const SizedBox(height: 12),
            ],
            if (shopping && all.isEmpty && list.items.isNotEmpty) ...[
              const NoteBox(icon: LucideIcons.circleCheck, tone: NoteTone.good, text: 'Đã mua đủ. Bấm Hoàn thành để kết thúc.'),
              const SizedBox(height: 12),
            ],
            if (!list.status.isOpen && left.isNotEmpty && done.isNotEmpty) ...[Text('Chưa mua ${left.length} món', style: AppText.section), const SizedBox(height: 8)],
          ])
            box(note),
          if (shared) ...[
            SliverToBoxAdapter(
              child: ChoiceRow<_Share>(
                options: {for (final s in _Share.values) s: s == _Share.all ? s.label : '${s.label} (${all.where((i) => isIn(i, s)).length})'},
                isSelected: (s) => s == share,
                onChanged: (s) => setState(() => _share = s),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            if (left.isEmpty) box(Text(share == _Share.mine ? 'Bạn không còn món nào phải mua.' : 'Món nào cũng đã có người mua.', style: AppText.body.copyWith(color: AppColors.muted)), const EdgeInsets.fromLTRB(16, 4, 16, 12)),
          ],
          for (final category in _catalog.categories)
            if ([for (final i in left) if (_catalog.foodOf(i.foodId).categoryId == category.id) i] case final items when items.isNotEmpty) ...[
              box(
                Row(
                  children: [
                    FoodTile(category.art ?? FoodArt.fallback, tint: AppColors.tints[category.art] ?? AppColors.neutral, size: 32),
                    const SizedBox(width: 8),
                    Expanded(child: Semantics(header: true, child: Text(category.name, style: AppText.section))),
                  ],
                ),
                const EdgeInsets.fromLTRB(16, 4, 16, 8),
              ),
              SliverPanel(count: items.length, itemBuilder: (_, i) => _row(list, items[i])),
              const SliverToBoxAdapter(child: SizedBox(height: 14)),
            ],
          if (done.isNotEmpty) ...[
            SliverToBoxAdapter(child: _boughtHeader(done.length, showBought)),
            if (showBought) SliverPanel(count: done.length, itemBuilder: (_, i) => _row(list, done[i])),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  Widget _boughtHeader(int count, bool open) => Semantics(
    button: true,
    expanded: open,
    child: InkWell(
      onTap: () => setState(() => _showBought = !open),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMinTouch),
          child: Row(
            children: [
              Icon(open ? LucideIcons.chevronDown : LucideIcons.chevronRight, size: 20, color: AppColors.ink),
              const SizedBox(width: 6),
              Expanded(child: Text('Đã mua $count món', style: AppText.section)),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _row(ShoppingList list, ShoppingItem item) {
    final food = _catalog.foodOf(item.foodId);
    final shopping = list.status == ListStatus.shopping, bought = item.bought != null;
    final price = item.bought?.price;
    // Nhà một người thì không cần nói ai mua.
    final who = _store.eaters.length < 2 ? null : _store.nameOf(bought ? item.bought!.by : item.assignedTo);
    final notes = [if (price != null) '${formatNumber(price)} đ', if (who != null) bought ? '$who đã mua' : '$who mua'];
    return ListRow(
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (shopping) ...[TickCircle(checked: bought, label: bought ? 'Bỏ đánh dấu ${food.name}' : 'Đánh dấu đã mua ${food.name}', onPressed: () => _tick(item)), const SizedBox(width: 4)],
          FoodArt(artOf(_catalog, food), size: 30),
        ],
      ),
      title: food.name,
      subtitle: notes.isEmpty ? null : notes.join(' · '),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 130),
        child: Text(_amountOf(item), textAlign: TextAlign.end, style: AppText.rowTitle),
      ),
      onTap: switch (list.status) {
        ListStatus.shopping => () => _openBuy(item.id),
        ListStatus.draft => () => _editLine(item),
        _ => null,
      },
    );
  }
}
