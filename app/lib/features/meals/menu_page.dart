import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/dates.dart';
import '../../data/home_store.dart';
import '../../data/meals.dart';
import '../../data/request_id.dart';
import '../../data/suggest.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/form.dart';
import '../../ui/headers.dart';
import '../../ui/inputs.dart';
import '../../ui/panels.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import '../eating/eaters_choice.dart';
import '../outcome.dart';

/// Chọn mấy ngày, bữa nào, mấy người để app gợi ý thực đơn từ đồ trong tủ. Trả về [Outcome] khi đã lưu.
class MenuPage extends StatefulWidget {
  const MenuPage({super.key, required this.store, required this.today});

  final HomeStore store;
  final DateTime today;

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> with FormSubmit {
  /// Mở ra ở ngày đầu tiên còn trống bữa tối.
  late DateTime _from = [for (var i = 0; i < 14; i++) addDays(widget.today, i)].where((d) => !widget.store.meals.any((m) => m.day == d && m.time == MealTime.dinner)).firstOrNull ?? widget.today;
  int _days = 3, _dishes = 2;
  final _times = {MealTime.dinner};
  late int _servings = widget.store.usualServings;
  late Set<int> _eaters = {for (final e in widget.store.eaters) e.userId};

  void _change(VoidCallback change) => setState(() {
    change();
    formError = null;
  });

  Future<void> _next() => submit({}, () async {
    final dishes = await widget.store.suggestMenu(from: _from, days: _days, times: _times, dishes: _dishes, servings: _servings, eaters: EatersChoice.toSend(widget.store, _eaters));
    if (!mounted) return;
    if (dishes == null || dishes.isEmpty) {
      setState(() => formError = dishes == null ? 'Những bữa này đã có món cả rồi. Bạn chọn ngày hoặc bữa khác nhé.' : 'Chưa có công thức phù hợp để gợi ý.');
      return;
    }
    final done = await Navigator.of(context).push<Outcome>(MaterialPageRoute(builder: (_) => _ReviewPage(store: widget.store, dishes: dishes, servings: _servings)));
    if (done != null) close(done);
  });

  @override
  Widget build(BuildContext context) => FormPage(
    title: 'Gợi ý thực đơn',
    action: PrimaryButton('Xem gợi ý', busy: busy, onPressed: _next),
    children: [
      ...formErrorBox,
      Text('App xếp món cho các bữa còn trống, ưu tiên đồ sắp hết hạn trong tủ. Bạn xem lại rồi mới lưu.', style: AppText.body.copyWith(color: AppColors.muted)),
      const SizedBox(height: 16),
      Text('Bắt đầu từ', style: AppText.label),
      const SizedBox(height: 8),
      DayPicker(today: widget.today, start: widget.today, count: 14, selected: _from, onChanged: (d) => _change(() => _from = d)),
      const SizedBox(height: 14),
      SettingLine(
        label: 'Trong',
        child: QuantityStepper(
          value: '$_days ngày',
          minusLabel: 'Bớt một ngày',
          plusLabel: 'Thêm một ngày',
          onMinus: _days > 1 ? () => _change(() => _days--) : null,
          onPlus: _days < 7 ? () => _change(() => _days++) : null,
        ),
      ),
      const SizedBox(height: 14),
      ChoiceGroup<MealTime>.many(
        label: 'Bữa',
        options: {for (final t in MealTime.values) t: t.label},
        selected: _times,
        onChanged: (t) => _change(() => _times.contains(t) && _times.length > 1 ? _times.remove(t) : _times.add(t)),
      ),
      const SizedBox(height: 14),
      ChoiceGroup<int>(
        label: 'Mỗi bữa trưa, tối',
        options: const {1: '1 món', 2: '2 món', 3: '3 món'},
        selected: _dishes,
        onChanged: (n) => _change(() => _dishes = n),
      ),
      const SizedBox(height: 14),
      EatersChoice(store: widget.store, selected: _eaters, onChanged: (v) => _change(() => _eaters = v)),
      PeopleLine(label: 'Nấu cho', value: _servings, onChanged: (n) => _change(() => _servings = n)),
    ],
  );
}

/// Xem lại thực đơn: bỏ bớt món, đổi món khác, rồi mới xếp vào kế hoạch.
class _ReviewPage extends StatefulWidget {
  const _ReviewPage({required this.store, required this.dishes, required this.servings});

  final HomeStore store;
  final List<MenuDish> dishes;
  final int servings;

  @override
  State<_ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<_ReviewPage> with FormSubmit {
  final _scroll = ScrollController();
  final _request = RequestKey();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  List<MenuDish> get _kept => [for (final d in widget.dishes) if (d.on) d];
  Set<int> get _used => {for (final d in widget.dishes) d.recipeId};

  void _change(VoidCallback change) => setState(() {
    change();
    formError = null;
  });

  Future<void> _save() async {
    await submit({}, () async {
      final kept = _kept, added = await widget.store.saveMenu(kept, widget.servings, _request);
      close(Outcome('Đã xếp $added món vào kế hoạch', showDay: kept.first.day));
    });
    if (mounted && formError != null && _scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final days = {for (final d in widget.dishes) d.day}, count = _kept.length;
    return ActionPage(
      header: PageHeader('Thực đơn gợi ý', subtitle: 'Nấu cho ${widget.servings} người'),
      action: PrimaryButton(count == 0 ? 'Chọn ít nhất một món' : 'Xếp $count món vào kế hoạch', busy: busy, onPressed: count == 0 ? null : _save),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          ...formErrorBox,
          for (final day in days) ...[
            Semantics(header: true, child: Text(dayText(day), style: AppText.section)),
            const SizedBox(height: 8),
            Panel(children: [for (final d in widget.dishes) if (d.day == day) _row(d)]),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }

  Widget _row(MenuDish d) {
    final recipe = widget.store.recipeOf(d.recipeId)!;
    return Semantics(
      checked: d.on,
      child: ListRow(
        leading: CheckBox(d.on),
        title: recipe.name,
        subtitle: [d.time.label, ?recipe.kind?.label.toLowerCase()].join(' · '),
        struck: !d.on,
        onTap: () => _change(() => d.on = !d.on),
        trailing: d.on && d.canSwap(_used) ? AppIconButton(icon: LucideIcons.refreshCw, label: 'Đổi món khác thay ${recipe.name}', color: AppColors.green, onPressed: busy ? null : () => _change(() => d.swap(_used))) : null,
      ),
    );
  }
}
