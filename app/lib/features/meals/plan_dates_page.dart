import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/dates.dart';
import '../../data/home_store.dart';
import '../../data/meals.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/headers.dart';
import '../../ui/inputs.dart';
import '../../ui/panels.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import 'plan_needs_page.dart';

/// Chọn những ngày cần mua đồ (FR-12). Trả về [PlanDone] khi đã xong việc, null khi quay lại.
class PlanDatesPage extends StatefulWidget {
  const PlanDatesPage({super.key, required this.store, required this.today});

  final HomeStore store;
  final DateTime today;

  @override
  State<PlanDatesPage> createState() => _PlanDatesPageState();
}

class _PlanDatesPageState extends State<PlanDatesPage> {
  late DateTime _from = widget.today, _to = addDays(widget.today, kDaysPerPage - 1);

  /// Vừa chạm ngày đầu, đang chờ ngày cuối.
  bool _half = false;

  HomeStore get _store => widget.store;

  void _tap(DateTime day) => setState(() {
    _half = !(_half && day.isAfter(_from));
    if (_half) _from = day;
    _to = day;
  });

  bool _inside(DateTime day) => !day.isBefore(_from) && !day.isAfter(_to);

  Future<void> _next() async {
    setState(() => _half = false);
    final done = await Navigator.of(context).push<PlanDone>(MaterialPageRoute(builder: (_) => PlanNeedsPage(store: _store, from: _from, to: _to)));
    if (done != null) close(done);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _store,
    builder: (context, _) {
      final count = _store.meals.where((m) => _inside(m.day)).length;
      final again = _store.lists.any((l) => l.fromPlan && l.status.isOpen && !l.startsOn.isAfter(_to) && !l.endsOn.isBefore(_from));
      return ActionPage(
        header: const PageHeader('Mua cho những ngày nào?'),
        action: PrimaryButton('Xem trước', onPressed: _next),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(8, 14, 8, 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 14),
              child: Text('Chạm ngày đầu, rồi chạm ngày cuối. Chọn được tối đa 14 ngày tới.', style: AppText.body.copyWith(color: AppColors.muted)),
            ),
            // Sát lề hơn phần còn lại để bảy ô trên một hàng đủ rộng cho ngón tay.
            DayRangePicker(today: widget.today, from: _from, to: _to, marked: {for (final m in _store.meals) m.day}, onTap: _tap),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const DecoratedBox(decoration: BoxDecoration(color: AppColors.green, shape: BoxShape.circle), child: SizedBox.square(dimension: 6)),
                      const SizedBox(width: 8),
                      Expanded(child: Text('Ngày đã có món trong kế hoạch', style: AppText.small)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Panel(
                    children: [
                      Semantics(
                        liveRegion: true,
                        container: true,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_from == _to ? dayText(_from) : '${dayText(_from)} đến ${dayText(_to)}', style: AppText.section),
                              const SizedBox(height: 4),
                              Text(count == 0 ? 'Chưa có món nào trong những ngày này' : '$count món đã lên kế hoạch', style: AppText.small),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (again) ...[
                    const SizedBox(height: 16),
                    const NoteBox(icon: LucideIcons.triangleAlert, text: 'Những ngày này đã có một danh sách tạo từ kế hoạch. Tạo nữa có thể mua trùng.'),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
