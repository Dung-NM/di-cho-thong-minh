import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/dates.dart';
import '../../data/fridge.dart';
import '../../data/home_store.dart';
import '../../data/meals.dart';
import '../../data/plan_needs.dart';
import '../../data/request_id.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/form.dart';
import '../../ui/headers.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../../ui/states.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';

/// Kết thúc việc tạo danh sách từ kế hoạch: mở danh sách [listId] vừa lưu, mở kế hoạch, hoặc chỉ đóng lại.
typedef PlanDone = ({int? listId, bool openPlan});

/// Xem trước đồ cần mua rồi lưu thành danh sách nháp (FR-12).
class PlanNeedsPage extends StatefulWidget {
  const PlanNeedsPage({super.key, required this.store, required this.from, required this.to});

  final HomeStore store;
  final DateTime from;
  final DateTime to;

  @override
  State<PlanNeedsPage> createState() => _PlanNeedsPageState();
}

typedef _Key = ({int foodId, int unitId});

class _PlanNeedsPageState extends State<PlanNeedsPage> with FormSubmit {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final _scroll = ScrollController();
  final _request = RequestKey();

  PlanNeeds? _needs;

  /// Không tính được lần đầu, ví dụ mất mạng.
  String? _failed;

  // Những gì người dùng đổi so với phần app tính.
  final _amounts = <_Key, double>{};
  final _off = <_Key>{};
  final _forced = <_Key>{};
  bool? _showEnough;

  HomeStore get _store => widget.store;
  Fridge get _fridge => _store.fridge!;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_failed != null) setState(() => _failed = null);
    try {
      await _calculate();
    } on ApiException catch (e) {
      if (mounted) setState(() => _failed = e.message);
    }
  }

  Future<void> _calculate() async {
    final now = await _store.planNeeds(widget.from, widget.to);
    if (!mounted) return;
    setState(() {
      // Tính lại thì giữ phần người dùng đã chỉnh ở những dòng có số không đổi.
      final before = {for (final r in _needs?.rows ?? const <Need>[]) r.key: r};
      final same = {for (final r in now.rows) if (before[r.key]?.buy == r.buy && before[r.key]?.full == r.full) r.key};
      _amounts.removeWhere((k, _) => !same.contains(k));
      _off.retainAll(same);
      _forced.retainAll(same);
      _needs = now;
    });
  }

  List<Need> get _buying => [for (final r in _needs!.rows) if (r.buy > 0) r, for (final r in _needs!.rows) if (r.buy == 0 && _forced.contains(r.key)) r];
  List<Need> get _enough => [for (final r in _needs!.rows) if (r.buy == 0 && !_forced.contains(r.key)) r];
  double _amountOf(Need r) => _amounts[r.key] ?? (r.buy > 0 ? r.buy : r.full);

  void _change(VoidCallback change) => setState(() {
    change();
    formError = null;
  });

  void _force(Need r) {
    _change(() => _forced.add(r.key));
    showToastOn(_messenger.currentState!, 'Đã đưa ${_nameOf(r)} vào phần cần mua');
  }

  Future<void> _save() async {
    final needs = _needs!, today = needs.startsOn;
    final lines = [for (final r in _buying) if (!_off.contains(r.key)) (foodId: r.foodId, quantity: _amountOf(r), unitId: r.unitId)];
    final name = 'Mua cho ${needs.startsOn == needs.endsOn ? shortDate(today) : '${shortDate(today)} đến ${shortDate(needs.endsOn)}'}';
    await submit({}, () async {
      try {
        final id = await _store.savePlanList(needs, name, lines, _request.of('${needs.stamp} $lines'));
        close((listId: id, openPlan: false));
      } on ApiException catch (e) {
        if (e.code == 'plan_changed') await _calculate();
        rethrow;
      }
    });
    if (mounted && formError != null && _scroll.hasClients) _scroll.jumpTo(0); // lỗi hiện ở đầu trang
  }

  String _nameOf(Need r) => _fridge.catalog.foodOf(r.foodId).name;

  @override
  Widget build(BuildContext context) {
    final days = widget.from == widget.to ? dayText(widget.from) : '${dayText(widget.from)} đến ${dayText(widget.to)}';
    final (body, action) = _needs == null
        ? _failed == null
              ? (const _Calculating(), null)
              : (EmptyState(icon: LucideIcons.wifiOff, title: 'Chưa tính được', message: _failed!), PrimaryButton('Thử lại', onPressed: _start))
        : _needs!.meals == 0
        ? (
            const EmptyState(icon: LucideIcons.calendarDays, title: 'Chưa có món nào', message: 'Kế hoạch những ngày này còn trống. Thêm món trước, app sẽ tính giúp cần mua gì.'),
            PrimaryButton('Mở kế hoạch', onPressed: () => close((listId: null, openPlan: true))),
          )
        : (_rows(), _action());
    return ActionPage(messenger: _messenger, header: PageHeader('Cần mua', subtitle: days), body: body, action: action);
  }

  Widget _action() {
    final buying = _buying, count = buying.where((r) => !_off.contains(r.key)).length;
    if (buying.isEmpty) return PrimaryButton('Xong', onPressed: () => close((listId: null, openPlan: false)));
    return PrimaryButton(count == 0 ? 'Chọn ít nhất một món' : 'Lưu $count món thành danh sách', busy: busy, onPressed: count == 0 ? null : _save);
  }

  Widget _rows() {
    final buying = _buying, enough = _enough, open = _showEnough ?? buying.isEmpty;
    final notes = [
      if (_needs!.earlier > 0)
        'Trước những ngày này còn ${_needs!.earlier} món sẽ nấu bằng đồ trong tủ. Lúc bạn cần tới thì tủ có thể đã vơi.',
      if (buying.any((r) => r.check)) 'Có món ghi theo đơn vị không đổi qua lại được. Bạn kiểm tra kẻo mua thừa.',
    ];
    Widget box(Widget child, [double below = 14]) => SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, below), child: child));
    return CustomScrollView(
      controller: _scroll,
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 14)),
        box(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: formErrorBox), 0),
        if (buying.isEmpty)
          box(
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              child: EmptyContent(icon: LucideIcons.refrigerator, title: 'Tủ đã đủ', message: 'Đồ còn hạn trong tủ đủ nấu mọi món đã lên kế hoạch, không cần mua thêm.'),
            ),
          ),
        for (final n in notes) box(NoteBox(icon: LucideIcons.triangleAlert, text: n)),
        if (buying.isNotEmpty) SliverPanel(count: buying.length, itemBuilder: (_, i) => _buyRow(buying[i])),
        if (enough.isNotEmpty) ...[
          if (buying.isNotEmpty) const SliverToBoxAdapter(child: SizedBox(height: 12)),
          box(_enoughTitle(enough.length, open), 4),
          if (open) SliverPanel(count: enough.length, itemBuilder: (_, i) => _enoughRow(enough[i])),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _buyRow(Need r) {
    final on = !_off.contains(r.key), quantity = _amountOf(r), unit = _fridge.catalog.unitOf(r.unitId), name = _nameOf(r);
    final less = unit.down(quantity);
    void set(double q) => _change(() => _amounts[r.key] = q);
    final stepper = !on
        ? null
        : QuantityStepper(
            value: '${formatNumber(quantity)} ${unit.name}',
            minValueWidth: 58,
            minusLabel: 'Giảm $name',
            plusLabel: 'Tăng $name',
            onMinus: less == null ? null : () => set(less),
            onPlus: () => set(unit.up(quantity)),
          );
    // Chữ to hoặc máy hẹp thì nút cộng trừ xuống dòng dưới, nhường chỗ cho tên món.
    final tight = MediaQuery.textScalerOf(context).scale(10) > 11.5 || MediaQuery.sizeOf(context).width < 360;
    return Semantics(
      checked: on,
      child: ListRow(
        leading: _Box(on),
        title: name,
        struck: !on,
        onTap: () => _change(() => on ? _off.add(r.key) : _off.remove(r.key)),
        trailing: tight || stepper == null ? null : ConstrainedBox(constraints: const BoxConstraints(maxWidth: 200), child: stepper),
        below: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (tight && stepper != null) Align(alignment: Alignment.centerRight, child: Padding(padding: const EdgeInsets.only(bottom: 6), child: stepper)),
            Padding(
              padding: const EdgeInsets.only(left: 38),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.why(_fridge, forced: r.buy == 0), style: AppText.small),
                  if (r.check) Text('Kiểm tra: khác đơn vị', style: AppText.small.copyWith(fontWeight: FontWeight.w600, color: AppColors.warning)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _enoughTitle(int count, bool open) => Semantics(
    button: true,
    expanded: open,
    child: InkWell(
      onTap: () => setState(() => _showEnough = !open),
      borderRadius: BorderRadius.circular(AppRadius.field),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: kMinTouch),
        child: Row(
          children: [
            Icon(open ? LucideIcons.chevronDown : LucideIcons.chevronRight, size: 20, color: AppColors.ink),
            const SizedBox(width: 8),
            Expanded(child: Text('Tủ đã có đủ $count món', style: AppText.section)),
          ],
        ),
      ),
    ),
  );

  Widget _enoughRow(Need r) => ListRow(
    title: _nameOf(r),
    subtitle: r.why(_fridge),
    trailing: LinkButton('Vẫn mua', semanticLabel: 'Vẫn mua ${_nameOf(r)}', onPressed: busy ? null : () => _force(r)),
  );
}

/// Ô đánh dấu mua hay không.
class _Box extends StatelessWidget {
  const _Box(this.on);

  final bool on;

  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 26,
    decoration: BoxDecoration(
      color: on ? AppColors.green : AppColors.surface,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: on ? AppColors.green : AppColors.chevron, width: 2),
    ),
    child: on ? const Icon(LucideIcons.check, size: 18, color: AppColors.surface) : null,
  );
}

class _Calculating extends StatelessWidget {
  const _Calculating();

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(color: AppColors.green),
        const SizedBox(height: 16),
        Text('Đang tính đồ cần mua', style: AppText.body.copyWith(color: AppColors.muted)),
      ],
    ),
  );
}
