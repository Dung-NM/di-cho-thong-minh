import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../data/server_status.dart';
import '../ui/buttons.dart';
import '../ui/inputs.dart';
import '../ui/panels.dart';
import '../ui/states.dart';
import '../ui/tab_page.dart';
import '../ui/tokens.dart';
import 'not_ready.dart';

/// Bảy ngày của trang thứ [page]; trang 0 bắt đầu từ hôm nay để không mở ra toàn ngày đã qua.
List<DateTime> planDays(DateTime today, int page) => [for (var i = 0; i < 7; i++) DateTime(today.year, today.month, today.day + page * 7 + i)];

String shortDate(DateTime d) => '${d.day}/${d.month}';
String weekdayShort(DateTime d) => d.weekday == DateTime.sunday ? 'CN' : 'T${d.weekday + 1}';

class MealsTab extends StatefulWidget {
  const MealsTab({super.key, required this.server, required this.today});

  final ServerStatus server;
  final DateTime today;

  @override
  State<MealsTab> createState() => _MealsTabState();
}

class _MealsTabState extends State<MealsTab> {
  int _section = 0;
  int _week = 0;

  @override
  Widget build(BuildContext context) {
    final onPlan = _section == 0;
    return TabPage(
      title: 'Bữa ăn',
      server: widget.server,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: SegmentedTabs(labels: const ['Kế hoạch', 'Công thức'], index: _section, onChanged: (i) => setState(() => _section = i)),
          ),
          Expanded(
            child: onPlan
                ? _plan()
                : const EmptyState(
                    art: ['r_canhchua', 'r_suonram', 'r_trungchien'],
                    title: 'Chưa có công thức nào',
                    message: 'Ghi lại món nhà hay nấu để xếp vào kế hoạch và tính đồ cần mua.',
                  ),
          ),
        ],
      ),
      action: onPlan
          ? PrimaryButton('Tạo danh sách mua', icon: LucideIcons.shoppingBasket, onPressed: notReady(context, 'Tạo danh sách mua'))
          : PrimaryButton('Thêm công thức', icon: LucideIcons.plus, onPressed: notReady(context, 'Thêm công thức')),
    );
  }

  Widget _plan() {
    final days = planDays(widget.today, _week);
    return ListView(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 24),
      children: [
        Row(
          children: [
            AppIconButton(icon: LucideIcons.chevronLeft, label: '7 ngày trước', onPressed: () => setState(() => _week--)),
            Expanded(
              child: Text('${shortDate(days.first)} đến ${shortDate(days.last)}', textAlign: TextAlign.center, style: AppText.value),
            ),
            AppIconButton(icon: LucideIcons.chevronRight, label: '7 ngày sau', onPressed: () => setState(() => _week++)),
          ],
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Panel(children: [for (final day in days) _DayRow(day: day, isToday: day == DateUtils.dateOnly(widget.today))]),
        ),
      ],
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.day, required this.isToday});

  final DateTime day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final color = isToday ? AppColors.onSun : AppColors.ink;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
        child: Row(
          children: [
            Container(
              // Rộng theo cỡ chữ nhưng bằng nhau ở mọi dòng để tên món thẳng hàng.
              width: MediaQuery.textScalerOf(context).scale(28) + 16,
              padding: const EdgeInsets.symmetric(vertical: 5),
              decoration: BoxDecoration(color: isToday ? AppColors.sunSoft : null, borderRadius: BorderRadius.circular(AppRadius.field)),
              child: Column(
                children: [
                  Text(isToday ? 'Nay' : weekdayShort(day), style: AppText.nav.copyWith(color: color)),
                  Text('${day.day}', style: AppText.section.copyWith(fontSize: 18, color: color)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text('Chưa có món', style: AppText.small.copyWith(fontSize: 15))),
            AppIconButton(icon: LucideIcons.plus, label: 'Thêm món ngày ${shortDate(day)}', color: AppColors.green, onPressed: notReady(context, 'Thêm món')),
          ],
        ),
      ),
    );
  }
}
