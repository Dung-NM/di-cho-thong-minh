import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/dates.dart';
import '../../data/home_store.dart';
import '../../data/meals.dart';
import '../../ui/buttons.dart';
import '../../ui/food_art.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../../ui/states.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import '../store_status.dart';
import 'add_meal_page.dart';
import 'cook_page.dart';
import 'dish_tile.dart';
import 'ideas_page.dart';
import 'meal_sheet.dart';
import 'menu_page.dart';
import '../outcome.dart';
import 'recipe_edit_page.dart';
import 'recipe_page.dart';

/// Kế hoạch bữa ăn (FR-11) và công thức của nhà (FR-10).
class MealsTab extends StatefulWidget {
  const MealsTab({super.key, required this.store, required this.today, required this.onFromPlan});

  final HomeStore store;
  final DateTime today;

  /// Tạo danh sách mua từ kế hoạch (FR-12).
  final VoidCallback onFromPlan;

  @override
  State<MealsTab> createState() => MealsTabState();
}

class MealsTabState extends State<MealsTab> {
  RecipeShelf _shelf = RecipeShelf.all;

  final _query = TextEditingController();
  bool _onPlan = true;
  int _page = 0;

  HomeStore get _store => widget.store;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  /// Về kế hoạch của tuần này.
  void showPlan() => setState(() {
    _onPlan = true;
    _page = 0;
  });

  Future<void> _refresh() async {
    try {
      await _store.refresh();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message);
    }
  }

  // ---------- Mở màn con ----------

  Future<T?> _push<T>(Widget page) => Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

  void _report(Outcome? done) {
    if (done == null || !mounted) return;
    if (done.showDay case final day?) {
      setState(() {
        _onPlan = true;
        _page = pageOf(day, widget.today).clamp(kFirstPage, kLastPage);
      });
    }
    reportOutcome(context, done);
  }

  Future<void> _add(DateTime day) async => _report(await _push<Outcome>(AddMealPage(store: _store, today: widget.today, day: day, servings: _store.usualServings)));

  Future<void> _suggest() async => _report(await _push<Outcome>(MenuPage(store: _store, today: widget.today)));

  Future<void> _ideas() async => _report(await _push<Outcome>(IdeasPage(store: _store, today: widget.today)));

  Future<void> _openMeal(Meal meal) async {
    final recipe = _store.recipeOf(meal.recipeId)!;
    final done = await showAppSheet<MealSheetResult>(context, title: recipe.name, child: MealSheet(store: _store, meal: meal, today: widget.today));
    if (done == null || !mounted) return;
    switch (done.next) {
      case MealNext.done:
        _report(done.outcome);
      case MealNext.recipe:
        await _openRecipe(meal.recipeId, servings: done.servings, meal: _store.mealOf(meal.id));
      case MealNext.cook:
        _report(await _push<Outcome>(CookPage(store: _store, recipe: recipe, today: widget.today, servings: done.servings, meal: _store.mealOf(meal.id))));
    }
  }

  Future<void> _openRecipe(int id, {int? servings, Meal? meal, bool justSaved = false}) async {
    if (!mounted) return;
    _report(await _push<Outcome>(RecipePage(store: _store, recipeId: id, today: widget.today, servings: servings, meal: meal, justSaved: justSaved)));
  }

  Future<void> _newRecipe([String name = '']) async {
    final id = await _push<int>(RecipeEditPage(store: _store, name: name));
    if (id == null) return;
    _query.clear();
    await _openRecipe(id, justSaved: true);
  }

  // ---------- Hiện ----------

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _store,
    builder: (context, _) => TabPage(
      title: 'Bữa ăn',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: SegmentedTabs(labels: const ['Kế hoạch', 'Công thức'], index: _onPlan ? 0 : 1, onChanged: (i) => setState(() => _onPlan = i == 0)),
          ),
          Expanded(
            child: _store.fridge == null
                ? NothingYet(_store, what: _onPlan ? 'kế hoạch' : 'công thức')
                : RefreshIndicator(color: AppColors.green, onRefresh: _refresh, child: _onPlan ? _plan() : _recipes()),
          ),
        ],
      ),
      action: _store.fridge == null
          ? NothingYet.retryButton(_store)
          : _onPlan
          ? PrimaryButton('Tạo danh sách mua', icon: LucideIcons.shoppingBasket, onPressed: widget.onFromPlan)
          : PrimaryButton('Thêm công thức', icon: LucideIcons.plus, onPressed: _newRecipe),
    ),
  );

  List<Widget> _notes(String what) => storeNotes(_store, offline: 'Chưa kết nối được máy chủ. Đây là $what tải từ lần trước.');

  Widget _plan() {
    final days = planDays(widget.today, _page);
    return ListView(
      key: const PageStorageKey('ke-hoach'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 24),
      children: [
        Row(
          children: [
            AppIconButton(icon: LucideIcons.chevronLeft, label: '7 ngày trước', onPressed: _page > kFirstPage ? () => setState(() => _page--) : null),
            Expanded(
              child: Text('${dateNear(days.first, widget.today)} đến ${dateNear(days.last, widget.today)}', textAlign: TextAlign.center, style: AppText.value),
            ),
            AppIconButton(icon: LucideIcons.chevronRight, label: '7 ngày sau', onPressed: _page < kLastPage ? () => setState(() => _page++) : null),
          ],
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ..._notes('kế hoạch'),
              ButtonPair(
                secondary: SecondaryButton('Hôm nay nấu gì', onPressed: _ideas),
                primary: SecondaryButton('Gợi ý thực đơn', onPressed: _suggest),
              ),
              const SizedBox(height: 12),
              Panel(
                children: [
                  for (final day in days)
                    _DayRow(
                      store: _store,
                      day: day,
                      isToday: day == widget.today,
                      meals: [for (final m in _store.meals) if (m.day == day) m],
                      onAdd: () => _add(day),
                      onOpen: _openMeal,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _recipes() {
    if (_store.dishes.isEmpty && _store.error == null) {
      return const EmptyState(
        art: ['r_canhchua', 'r_suonram', 'r_trungchien'],
        title: 'Chưa có công thức nào',
        message: 'Ghi lại món nhà hay nấu để xếp vào kế hoạch và tính đồ cần mua.',
      );
    }
    final text = _query.text.trim();
    final all = _store.dishesIn(_shelf), found = [for (final r in all) if (r.matches(text, _store.fridge!.catalog)) r];
    return CustomScrollView(
      key: const PageStorageKey('cong-thuc'),
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              children: [
                ..._notes('công thức'),
                SearchField(hint: 'Tìm món hoặc nguyên liệu', controller: _query, onChanged: (_) => setState(() {})),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: ChoiceRow<RecipeShelf>(options: {for (final s in RecipeShelf.values) s: s.label}, isSelected: (s) => s == _shelf, onChanged: (s) => setState(() => _shelf = s)),
          ),
        ),
        if (found.isNotEmpty)
          SliverPanel(count: found.length, itemBuilder: (_, i) => _recipeRow(found[i]))
        else if (text.isNotEmpty)
          SliverToBoxAdapter(child: NoRecipeFound(text, onAdd: _newRecipe))
        else
          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(32, 24, 32, 0), child: Text(_nothingIn(_shelf), textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.muted)))),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  static String _nothingIn(RecipeShelf shelf) => switch (shelf) {
    RecipeShelf.fridge => 'Tủ chưa có đồ cho công thức nào. Cất đồ vào tủ rồi xem lại nhé.',
    RecipeShelf.favourite => 'Mở một công thức rồi bấm hình trái tim để giữ món đó ở đây.',
    RecipeShelf.popular => 'Món được các nhà xếp vào kế hoạch sẽ hiện ở đây.',
    RecipeShelf.shared => 'Chưa có công thức có sẵn nào.',
    _ => 'Nhà mình chưa ghi công thức nào. Bấm Thêm công thức để ghi món hay nấu.',
  };

  Widget _recipeRow(Recipe r) => ListRow(
    leading: DishTile(_store, r),
    title: r.name,
    subtitle: _shelf == RecipeShelf.popular
        ? '${r.homes} nhà đang nấu'
        : _shelf == RecipeShelf.fridge
        ? _store.suggestions[r.id]!.why(_store.fridge!.catalog)
        : ['${r.servings} người', '${r.ingredients.length} nguyên liệu', if (r.isShared && _shelf != RecipeShelf.shared) 'có sẵn'].join(' · '),
    trailing: r.hidden
        ? const Tag('Bị ẩn')
        : _store.isRisky(r.id)
        ? const Icon(LucideIcons.triangleAlert, size: 18, color: AppColors.warning, semanticLabel: 'Có người dị ứng')
        : _store.favourites.contains(r.id) && _shelf != RecipeShelf.favourite
        ? const Icon(Icons.favorite, size: 18, color: AppColors.danger, semanticLabel: 'Yêu thích')
        : null,
    showChevron: true,
    onTap: () => _openRecipe(r.id),
  );
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.store, required this.day, required this.isToday, required this.meals, required this.onAdd, required this.onOpen});

  final HomeStore store;
  final DateTime day;
  final bool isToday;
  final List<Meal> meals;
  final VoidCallback onAdd;
  final ValueChanged<Meal> onOpen;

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
            const SizedBox(width: 8),
            Expanded(
              child: meals.isEmpty
                  ? Padding(padding: const EdgeInsets.only(left: 4), child: Text('Chưa có món', style: AppText.small.copyWith(fontSize: 15)))
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final m in meals) _meal(context, m)]),
            ),
            AppIconButton(icon: LucideIcons.plus, label: 'Thêm món ngày ${shortDate(day)}', color: AppColors.green, onPressed: onAdd),
          ],
        ),
      ),
    );
  }

  Widget _meal(BuildContext context, Meal m) {
    final recipe = store.recipeOf(m.recipeId)!;
    // Chữ to trên máy hẹp: bỏ hình, nhường chỗ cho tên món.
    final roomy = MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) >= 240;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () => onOpen(m),
          borderRadius: BorderRadius.circular(AppRadius.field),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 50),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Row(
                children: [
                  if (roomy) ...[FoodArt(artOfDish(store, recipe), size: 34), const SizedBox(width: 10)],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [Text(recipe.name, style: AppText.rowTitle), Text('${m.time.label} · ${m.servings} người${m.cooked ? ' · đã nấu' : ''}', style: AppText.small)],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
