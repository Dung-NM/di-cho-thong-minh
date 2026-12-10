import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/home_store.dart';
import '../../data/meals.dart';
import '../../data/request_id.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/form.dart';
import '../../ui/headers.dart';
import '../../ui/inputs.dart';
import '../../ui/panels.dart';
import '../../ui/states.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import '../outcome.dart';
import 'recipe_edit_page.dart';

/// Không tìm thấy công thức nào khớp: cho thêm ngay với tên vừa gõ.
class NoRecipeFound extends StatelessWidget {
  const NoRecipeFound(this.text, {super.key, required this.onAdd});

  final String text;
  final ValueChanged<String> onAdd;

  @override
  Widget build(BuildContext context) {
    final name = text.characters.first.toUpperCase() + text.characters.skip(1).string;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: Column(
        children: [
          Text('Không có công thức “$text”', textAlign: TextAlign.center, style: AppText.sheetTitle),
          const SizedBox(height: 12),
          Text('Thử tên khác hoặc thêm công thức mới.', textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.muted)),
          const SizedBox(height: 16),
          SecondaryButton('Thêm “$name”', icon: LucideIcons.plus, color: AppColors.green, onPressed: () => onAdd(name)),
        ],
      ),
    );
  }
}

/// Xếp một món vào kế hoạch (FR-11). Trả về [Outcome] khi thêm xong.
class AddMealPage extends StatefulWidget {
  const AddMealPage({super.key, required this.store, required this.today, required this.day, required this.servings, this.recipeId});

  final HomeStore store;
  final DateTime today;
  final DateTime day;
  final int servings;

  /// Món chọn sẵn khi mở từ một công thức.
  final int? recipeId;

  @override
  State<AddMealPage> createState() => _AddMealPageState();
}

class _AddMealPageState extends State<AddMealPage> with FormSubmit {
  final _query = TextEditingController();
  final _scroll = ScrollController();
  final _request = RequestKey();
  late DateTime _day = widget.day;
  late int _servings = widget.servings;
  late int? _recipeId = widget.recipeId;

  /// Món chọn sẵn hay vừa thêm đứng đầu để thấy ngay.
  late int? _first = widget.recipeId;
  MealTime _time = MealTime.dinner;

  HomeStore get _store => widget.store;

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _change(VoidCallback change) => setState(() {
    change();
    formError = null;
  });

  Future<void> _save(Recipe recipe) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await submit({}, () async {
      await _store.addMeal(day: _day, time: _time, recipeId: recipe.id, servings: _servings, requestId: _request.of((_day, _time, recipe.id, _servings)));
      close(Outcome('Đã thêm ${recipe.name} vào ${dayText(_day)}', showDay: _day));
    });
    if (mounted && formError != null && _scroll.hasClients) _scroll.jumpTo(0); // lỗi hiện ở đầu trang
  }

  Future<void> _newRecipe([String name = '']) async {
    final id = await Navigator.of(context).push<int>(MaterialPageRoute(builder: (_) => RecipeEditPage(store: _store, name: name)));
    if (id == null || !mounted) return;
    _query.clear();
    _change(() => _recipeId = _first = id);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _store,
    builder: (context, _) {
      final all = [for (final r in _store.dishes) if (!r.hidden) r], chosen = _recipeId == null ? null : _store.recipeOf(_recipeId!);
      if (all.isEmpty) {
        return ActionPage(
          header: const PageHeader('Thêm món vào kế hoạch'),
          action: PrimaryButton('Thêm công thức', icon: LucideIcons.plus, onPressed: _newRecipe),
          body: const EmptyState(
            art: ['r_canhchua', 'r_suonram', 'r_trungchien'],
            title: 'Chưa có công thức nào',
            message: 'Ghi món đầu tiên rồi xếp vào kế hoạch ngay.',
          ),
        );
      }
      final text = _query.text.trim(), catalog = _store.fridge!.catalog;
      final found = [for (final r in all) if (r.id == _first && r.matches(text, catalog)) r, for (final r in all) if (r.id != _first && r.matches(text, catalog)) r];
      Widget box(Widget child, double below) => SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, below), child: child));
      return ActionPage(
        header: const PageHeader('Thêm món vào kế hoạch'),
        action: PrimaryButton(chosen == null ? 'Chọn một món' : 'Thêm vào kế hoạch', busy: busy, onPressed: chosen == null ? null : () => _save(chosen)),
        body: CustomScrollView(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            const SliverToBoxAdapter(child: SizedBox(height: 14)),
            box(Column(children: formErrorBox), 0),
            box(DayPicker(today: widget.today, start: planDays(widget.today, pageOf(widget.day, widget.today)).first, count: 14, selected: _day, onChanged: (d) => _change(() => _day = d)), 14),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: ChoiceRow<MealTime>(options: {for (final t in MealTime.values) t: t.label}, isSelected: (t) => t == _time, onChanged: (t) => _change(() => _time = t)),
              ),
            ),
            box(PeopleLine(label: 'Nấu cho', value: _servings, onChanged: (n) => _change(() => _servings = n)), 14),
            box(SearchField(hint: 'Tìm món hoặc nguyên liệu', controller: _query, onChanged: (_) => setState(() {})), 14),
            if (found.isNotEmpty) SliverPanel(count: found.length, itemBuilder: (_, i) => _row(found[i])) else SliverToBoxAdapter(child: NoRecipeFound(text, onAdd: _newRecipe)),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      );
    },
  );

  Widget _row(Recipe r) {
    final on = r.id == _recipeId;
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: on,
        child: ListRow(
          title: r.name,
          subtitle: on ? _store.warningOf(r.id) : null,
          selected: on,
          leading: Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surface,
              border: Border.all(color: on ? AppColors.green : AppColors.chevron, width: 2),
            ),
            child: on ? const DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.green), child: SizedBox.square(dimension: 12)) : null,
          ),
          onTap: () => _change(() => _recipeId = r.id),
        ),
      ),
    );
  }
}
