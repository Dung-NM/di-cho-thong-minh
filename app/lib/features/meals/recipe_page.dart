import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/cooking.dart';
import '../../data/dates.dart';
import '../../data/fridge.dart';
import '../../data/home_store.dart';
import '../../data/meals.dart';
import '../../data/suggest.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/headers.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../../ui/states.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import '../food/food_tile.dart';
import '../shopping/choose_list_sheet.dart';
import 'add_meal_page.dart';
import 'cook_page.dart';
import '../outcome.dart';
import 'recipe_edit_page.dart';

/// Xem một công thức, lượng nguyên liệu tính theo số người (FR-10). Trả về [Outcome] khi đã xóa hoặc đã xếp vào kế hoạch.
class RecipePage extends StatefulWidget {
  const RecipePage({super.key, required this.store, required this.recipeId, required this.today, this.servings, this.meal, this.justSaved = false});

  final HomeStore store;
  final int recipeId;
  final DateTime today;

  /// Mở từ một bữa thì xem theo số người của bữa đó.
  final int? servings;
  final Meal? meal;
  final bool justSaved;

  @override
  State<RecipePage> createState() => _RecipePageState();
}

enum _Menu { edit, copy, delete }

class _RecipePageState extends State<RecipePage> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late int _id = widget.recipeId;

  /// Null là theo đúng số người của công thức.
  late int? _servings = widget.servings;

  /// Bản gần nhất, để màn vẫn còn nội dung trong lúc đang trượt ra sau khi xóa.
  Recipe? _recipe;
  bool _busy = false, _leaving = false;

  HomeStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    if (widget.justSaved) _toast('Đã lưu công thức');
  }

  /// Chờ vẽ xong mới báo: màn có thể vừa đổi từ "không còn nữa" sang công thức vừa lưu.
  void _toast(String message) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_messenger.currentState case final m?) showToastOn(m, message);
  });

  Future<void> _menu(Recipe recipe) async {
    final choice = await showAppSheet<_Menu>(
      context,
      title: recipe.name,
      child: Builder(
        builder: (context) => Column(
          children: [
            if (recipe.isShared) ...[
              Text('Công thức có sẵn dùng chung cho mọi nhà. Muốn đổi thì lưu thành bản riêng của nhà mình.', style: AppText.small),
              const SizedBox(height: 12),
              SecondaryButton('Sửa thành bản của nhà', icon: LucideIcons.copy, onPressed: () => Navigator.of(context).pop(_Menu.copy)),
            ] else ...[
              SecondaryButton('Sửa công thức', icon: LucideIcons.pencil, onPressed: () => Navigator.of(context).pop(_Menu.edit)),
              const SizedBox(height: 8),
              SecondaryButton('Xóa công thức', icon: LucideIcons.trash2, color: AppColors.danger, onPressed: () => Navigator.of(context).pop(_Menu.delete)),
            ],
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    choice == _Menu.delete ? await _delete(recipe) : await _edit(recipe, copy: choice == _Menu.copy);
  }

  Future<void> _edit(Recipe recipe, {bool copy = false}) async {
    final id = await Navigator.of(context).push<int>(MaterialPageRoute(builder: (_) => RecipeEditPage(store: _store, recipe: copy ? null : recipe, copyOf: copy ? recipe : null)));
    if (id == null || !mounted) return;
    setState(() => _id = id);
    _toast('Đã lưu công thức');
  }

  /// Nêu rõ món đang được xếp vào những ngày nào trước khi xóa.
  String _warning(Recipe recipe) {
    final days = {for (final m in _store.meals) if (m.recipeId == recipe.id && !m.day.isBefore(widget.today)) shortDate(m.day)}.toList();
    final past = _store.meals.any((m) => m.recipeId == recipe.id && m.day.isBefore(widget.today));
    if (days.isEmpty) return past ? 'Công thức sẽ mất khỏi danh sách và khỏi các bữa đã qua.' : 'Công thức sẽ mất khỏi danh sách.';
    final more = days.length > 5 ? ' và ${days.length - 5} ngày nữa' : '';
    return 'Món này đang có trong kế hoạch ngày ${days.take(5).join(', ')}$more. Xóa công thức sẽ bỏ món khỏi ${days.length == 1 ? '' : 'những '}ngày đó.';
  }

  Future<void> _delete(Recipe recipe) async {
    final yes = await confirmSheet(context, title: 'Xóa công thức?', message: _warning(recipe), confirm: 'Xóa công thức', cancel: 'Giữ lại', danger: true);
    if (!yes || !mounted || _busy) return;
    setState(() => _busy = _leaving = true);
    try {
      await _store.deleteRecipe(recipe.id);
      close(Outcome('Đã xóa ${recipe.name}', undo: () => _store.restoreRecipe(recipe.id), undone: 'Đã lấy lại ${recipe.name}'));
    } on ApiException catch (e) {
      if (mounted) setState(() => _busy = _leaving = false);
      _toast(e.message);
    }
  }

  Future<void> _favourite(Recipe recipe, bool on) async {
    try {
      await _store.setFavourite(recipe.id, on);
      _toast(on ? 'Đã thêm vào Yêu thích' : 'Đã bỏ khỏi Yêu thích');
    } on ApiException catch (e) {
      _toast(e.message);
    }
  }

  Future<void> _plan(Recipe recipe, int servings) async {
    final done = await Navigator.of(context).push<Outcome>(
      MaterialPageRoute(builder: (_) => AddMealPage(store: _store, today: widget.today, day: widget.today, servings: servings, recipeId: recipe.id)),
    );
    if (done != null) close(done);
  }

  Future<void> _cook(Recipe recipe, int servings) async {
    final meal = _store.mealOf(widget.meal?.id ?? 0);
    final done = await Navigator.of(context).push<Outcome>(
      MaterialPageRoute(builder: (_) => CookPage(store: _store, recipe: recipe, today: widget.today, servings: servings, meal: meal == null || meal.cooked ? null : meal)),
    );
    if (done != null) close(done);
  }

  Future<void> _buy(Recipe recipe, List<Ingredient> lines) async {
    final name = await showAppSheet<String>(
      context,
      title: 'Thêm ${lines.length} món vào danh sách nào?',
      child: ChooseListSheet(store: _store, newName: 'Mua nấu ${midSentence(recipe.name)}', day: widget.today, lines: [for (final l in lines) (foodId: l.foodId, quantity: l.quantity, unitId: l.unitId)]),
    );
    if (name != null) _toast('Đã thêm ${lines.length} món vào $name');
  }

  /// "Nhà còn 200 g, thiếu 300 g".
  Widget _stock(Ingredient i, Recipe recipe, int people, Fridge fridge) {
    final short = shortageOf(i, recipe, people, fridge, widget.today), have = fridge.stockText(fridge.catalog.foodOf(i.foodId), widget.today);
    if (have == null) return Text('Nhà không có', style: AppText.small);
    if (short == 0) return Text(have, style: AppText.small);
    return Text('$have, thiếu ${formatNumber(tidyAmount(short))} ${fridge.catalog.unitOf(i.unitId).name}', style: AppText.small.copyWith(color: AppColors.warning));
  }

  Widget _actions(Recipe recipe) {
    final on = _store.favourites.contains(recipe.id);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          selected: on,
          child: AppIconButton(
            icon: on ? Icons.favorite : LucideIcons.heart,
            label: on ? 'Bỏ khỏi yêu thích' : 'Thêm vào yêu thích',
            color: on ? AppColors.danger : AppColors.ink,
            onPressed: () => _favourite(recipe, !on),
          ),
        ),
        AppIconButton(icon: LucideIcons.ellipsisVertical, label: 'Tùy chọn công thức', onPressed: _busy ? null : () => _menu(recipe)),
      ],
    );
  }

  /// "Món mặn · Công thức có sẵn · 3 nhà đang nấu".
  static String? _about(Recipe r) {
    final parts = [?r.kind?.label, if (r.isShared) 'Công thức có sẵn', if (r.homes > 0) '${r.homes} nhà đang nấu'];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _store,
    builder: (context, _) {
      final now = _store.recipeOf(_id);
      if (now != null) _recipe = now;
      final recipe = _recipe;
      if (recipe == null || (now == null && !_leaving)) {
        return const Scaffold(
          body: Column(
            children: [
              PageHeader('Công thức'),
              Expanded(child: EmptyState(art: ['r_new'], title: 'Công thức này không còn nữa', message: 'Có người trong nhà vừa xóa công thức này.')),
            ],
          ),
        );
      }
      final people = _servings ?? recipe.servings, steps = recipe.stepList, fridge = _store.fridge!, missing = shortages(recipe, people, fridge, widget.today);
      return ActionPage(
        messenger: _messenger,
        header: PageHeader(recipe.name, trailing: _actions(recipe)),
        action: ButtonPair(
          primaryFlex: 1.6,
          secondary: SecondaryButton('Đã nấu', icon: LucideIcons.cookingPot, onPressed: _busy ? null : () => _cook(recipe, people)),
          primary: PrimaryButton('Thêm vào kế hoạch', busy: _busy, onPressed: () => _plan(recipe, people)),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            PeopleLine(label: 'Nấu cho', value: people, onChanged: (n) => setState(() => _servings = n)),
            if (_about(recipe) case final about?) ...[const SizedBox(height: 6), Text(about, style: AppText.small)],
            const SizedBox(height: 16),
            Semantics(header: true, child: Text('Nguyên liệu', style: AppText.section)),
            const SizedBox(height: 8),
            Panel(
              children: [
                for (final i in recipe.ingredients)
                  if (fridge.catalog.foodOf(i.foodId) case final food)
                    MergeSemantics(
                      child: ListRow(
                        leading: CatalogTile(fridge.catalog, food),
                        title: food.name,
                        detail: _stock(i, recipe, people, fridge),
                        trailing: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 130),
                          child: Text(recipe.amountText(i, people, fridge), textAlign: TextAlign.end, style: AppText.rowTitle),
                        ),
                      ),
                    ),
              ],
            ),
            if (missing.isNotEmpty) ...[
              const SizedBox(height: 10),
              SecondaryButton('Thêm ${missing.length} món thiếu vào danh sách mua', icon: LucideIcons.shoppingBasket, onPressed: _busy ? null : () => _buy(recipe, missing)),
            ],
            const SizedBox(height: 20),
            Semantics(header: true, child: Text('Cách nấu', style: AppText.section)),
            const SizedBox(height: 10),
            if (steps.isEmpty) Text('Chưa ghi cách nấu.', style: AppText.body.copyWith(color: AppColors.muted)),
            for (final (i, step) in steps.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: MergeSemantics(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: MediaQuery.textScalerOf(context).scale(steps.length > 9 ? 24 : 16) + 8,
                        child: Text('${i + 1}', style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.green)),
                      ),
                      Expanded(child: Text(step, style: AppText.body)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}
