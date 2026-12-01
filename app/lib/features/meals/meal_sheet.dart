import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/home_store.dart';
import '../../data/meals.dart';
import '../../data/request_id.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/tokens.dart';
import '../outcome.dart';

/// Đóng bảng rồi làm gì: báo [MealSheetResult.outcome], xem công thức, hay ghi là đã nấu.
enum MealNext { done, recipe, cook }

typedef MealSheetResult = ({MealNext next, Outcome? outcome, int servings});

/// Dời một bữa sang ngày khác, đổi số người, hoặc bỏ khỏi kế hoạch (FR-11).
class MealSheet extends StatefulWidget {
  const MealSheet({super.key, required this.store, required this.meal, required this.today});

  final HomeStore store;
  final Meal meal;
  final DateTime today;

  @override
  State<MealSheet> createState() => _MealSheetState();
}

class _MealSheetState extends State<MealSheet> with FormSubmit {
  late Meal _meal = widget.meal;
  late DateTime _day = widget.meal.day;
  late int _servings = widget.meal.servings;
  late final String _name = _store.recipeOf(widget.meal.recipeId)!.name;

  HomeStore get _store => widget.store;

  void _close(Outcome outcome) => close((next: MealNext.done, outcome: outcome, servings: _servings));
  void _open(MealNext next) => close((next: next, outcome: null, servings: _servings));

  void _change(VoidCallback change) => setState(() {
    change();
    formError = null;
  });

  Future<void> _save() async {
    final (old, day, servings) = (_meal, _day, _servings);
    if (day == old.day && servings == old.servings) return Navigator.of(context).pop();
    await submit({}, () async {
      try {
        await _store.updateMeal(old, day: day, servings: servings);
        final now = _store.mealOf(old.id);
        _close(
          day == old.day || now == null
              ? Outcome('Đã lưu $_name')
              : Outcome('Đã dời $_name sang ${dayText(day)}', undo: () => _store.updateMeal(now, day: old.day, servings: old.servings), undone: 'Đã đưa $_name về ${dayText(old.day)}'),
        );
      } on ApiException catch (e) {
        if (!mounted) return;
        final now = _store.mealOf(old.id);
        if (e.code == 'meal_gone' || (now == null && !e.offline)) return _close(Outcome(e.message));
        // Người khác vừa đổi: hiện kế hoạch mới để xem lại.
        if (e.code == 'changed') {
          _meal = now!;
          _day = now.day;
          _servings = now.servings;
        }
        rethrow;
      }
    });
  }

  Future<void> _remove() => submit({}, () async {
    final (meal, requestId) = (_meal, newRequestId());
    await _store.removeMeal(meal.id);
    _close(
      Outcome(
        'Đã bỏ $_name',
        undo: () => _store.addMeal(day: meal.day, time: meal.time, recipeId: meal.recipeId, servings: meal.servings, requestId: requestId),
        undone: 'Đã xếp lại $_name vào ${dayText(meal.day)}',
      ),
    );
  });

  @override
  Widget build(BuildContext context) {
    final where = Transform.translate(offset: const Offset(0, -12), child: Text('${_meal.time.label} ${dayText(_meal.day)}', style: AppText.small));
    if (_meal.cooked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          where,
          Text('Đã nấu cho ${_meal.servings} người. Bữa này không còn tính vào đồ cần mua.', style: AppText.body),
          const SizedBox(height: 16),
          SecondaryButton('Xem công thức', icon: LucideIcons.bookOpen, onPressed: () => _open(MealNext.recipe)),
        ],
      );
    }
    // Ngày đang xếp nằm trong hai tuần này; người khác vừa dời đi xa thì chuyển theo.
    final start = planDays(widget.today, pageOf(_meal.day, widget.today)).first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        where,
        ...formErrorBox,
        Text('Ngày nấu', style: AppText.label),
        const SizedBox(height: 8),
        DayPicker(today: widget.today, start: start, count: 14, selected: _day, onChanged: (d) => _change(() => _day = d)),
        const SizedBox(height: 12),
        PeopleLine(label: 'Nấu cho', value: _servings, onChanged: (n) => _change(() => _servings = n)),
        const SizedBox(height: 16),
        PrimaryButton('Lưu', busy: busy, onPressed: _save),
        const SizedBox(height: 8),
        SecondaryButton('Đã nấu món này', icon: LucideIcons.cookingPot, onPressed: busy ? null : () => _open(MealNext.cook)),
        const SizedBox(height: 8),
        SecondaryButton('Xem công thức', icon: LucideIcons.bookOpen, onPressed: busy ? null : () => _open(MealNext.recipe)),
        const SizedBox(height: 8),
        SecondaryButton('Bỏ khỏi kế hoạch', icon: LucideIcons.trash2, color: AppColors.danger, onPressed: busy ? null : _remove),
      ],
    );
  }
}
