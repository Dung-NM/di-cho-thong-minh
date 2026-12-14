import 'package:flutter/foundation.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/home_store.dart';
import '../../data/shopping.dart';
import '../../ui/buttons.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../../ui/states.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import '../store_status.dart';
import 'list_page.dart';
import 'new_list_sheet.dart';

/// Các danh sách mua của nhà (FR-03).
class ShoppingTab extends StatefulWidget {
  const ShoppingTab({super.key, required this.store, required this.today, required this.onFromPlan});

  final HomeStore store;
  final ValueListenable<DateTime> today;

  /// Tạo danh sách từ kế hoạch bữa ăn (FR-12).
  final VoidCallback onFromPlan;

  @override
  State<ShoppingTab> createState() => ShoppingTabState();
}

class ShoppingTabState extends State<ShoppingTab> {
  HomeStore get _store => widget.store;

  Future<void> _refresh() async {
    try {
      await _store.refresh();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message);
    }
  }

  Future<void> _create() async {
    final done = await showAppSheet<NewListResult>(context, title: 'Danh sách mới', child: NewListSheet(store: _store, today: widget.today.value));
    if (done == null || !mounted) return;
    done.listId == null ? widget.onFromPlan() : await _open(done.listId!, adding: true);
  }

  /// Mở danh sách nháp vừa lưu từ kế hoạch.
  void openSaved(int id) => _open(id, notice: 'Đã lưu danh sách nháp').ignore();

  /// Mở danh sách có món vừa được giao.
  void openAssigned(int id) => _open(id).ignore();

  Future<void> _open(int id, {bool adding = false, String? notice}) async {
    if (!adding && notice == null) _store.refreshQuietly().ignore(); // người khác có thể vừa đánh dấu
    final done = await Navigator.of(context).push<ListClosed>(MaterialPageRoute(builder: (_) => ListPage(store: _store, listId: id, today: widget.today, adding: adding, notice: notice)));
    if (done != null && mounted) showToast(context, done.message, onUndo: done.deleted ? () => _restore(id) : null);
  }

  Future<void> _restore(int id) async {
    try {
      await _store.restoreList(id);
      if (mounted) showToast(context, 'Đã lấy lại ${_store.listOf(id)?.name ?? 'danh sách'}');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, onUndo: e.offline ? () => _restore(id) : null, undoLabel: 'Thử lại');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_store, widget.today]),
    builder: (context, _) => TabPage(
      title: 'Đi chợ',
      body: _store.fridge == null
          ? NothingYet(_store, what: 'danh sách')
          : RefreshIndicator(color: AppColors.green, onRefresh: _refresh, child: _store.lists.isEmpty && _store.error == null && _store.notices.isEmpty ? _empty : _lists()),
      action: _store.fridge == null ? NothingYet.retryButton(_store) : PrimaryButton('Tạo danh sách', icon: LucideIcons.plus, onPressed: _create),
    ),
  );

  static const _empty = EmptyState(
    art: ['raumuong', 'caloc', 'tao'],
    title: 'Chưa có danh sách nào',
    message: 'Tạo danh sách đầu tiên, chọn nhanh những món nhà hay mua.',
  );

  Widget _lists() {
    final now = [for (final l in _store.lists) if (l.status.isOpen) l], before = [for (final l in _store.lists) if (!l.status.isOpen) l];
    final waiting = _store.waiting;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        ...storeNotes(_store, offline: 'Chưa kết nối được máy chủ. Đây là danh sách tải từ lần trước.${waiting == 0 ? '' : ' $waiting món đã đánh dấu đang chờ gửi.'}'),
        if (now.isNotEmpty) Panel(children: [for (final l in now) _row(l)]) else Text('Không có danh sách nào đang dùng.', style: AppText.body.copyWith(color: AppColors.muted)),
        if (before.isNotEmpty) ...[
          const SizedBox(height: 20),
          Semantics(header: true, child: Text('Trước đây', style: AppText.section)),
          const SizedBox(height: 8),
          Panel(children: [for (final l in before) _row(l)]),
          if (before.length == 50) ...[const SizedBox(height: 8), Text('Chỉ hiện 50 danh sách gần nhất.', style: AppText.small)],
        ],
      ],
    );
  }

  Widget _row(ShoppingList l) {
    final shopping = l.status == ListStatus.shopping;
    return ListRow(
      title: l.name,
      subtitle: '${l.span(widget.today.value)} · ${shopping ? 'đã mua ${l.boughtCount}/${l.items.length}' : '${l.items.length} món'}',
      trailing: Tag(l.status.label, active: shopping),
      showChevron: true,
      below: shopping && l.items.isNotEmpty ? ProgressLine(l.boughtCount / l.items.length) : null,
      onTap: () => _open(l.id),
    );
  }
}
