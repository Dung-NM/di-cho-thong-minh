import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/home_store.dart';
import '../../data/meals.dart';
import '../../data/models.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/inputs.dart';
import '../../ui/headers.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../../ui/states.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import 'dish_tile.dart';
import 'recipe_edit_page.dart';

/// Kho công thức có sẵn khi quản trị viên đang sửa. Mỗi thay đổi xong, máy chủ gửi lại cả kho.
class RecipeAdmin extends ChangeNotifier {
  RecipeAdmin(this._api);

  final ApiClient _api;
  List<Recipe>? recipes;
  bool _closed = false;

  Recipe? recipeOf(int id) => recipes?.where((r) => r.id == id).firstOrNull;

  Future<void> load() => _take(_api.get('/admin/recipes'));

  /// [recipe] null là thêm mới.
  Future<void> save(Recipe? recipe, RecipeDraft draft) =>
      _change(recipe == null ? _api.post('/admin/recipes', draft.toJson()) : _api.put('/admin/recipes/${recipe.id}', {'version': recipe.version, ...draft.toJson()}));
  Future<void> setHidden(Recipe r, bool hidden) => _change(_api.put('/admin/recipes/${r.id}/hidden', {'hidden': hidden}));
  Future<void> remove(Recipe r) => _change(_api.delete('/admin/recipes/${r.id}'));

  Future<void> _change(Future<Object?> reply) async {
    try {
      await _take(reply);
    } on ApiException catch (e) {
      if (!e.offline && e.field == null) await load().onError<ApiException>((_, _) {});
      rethrow;
    }
  }

  Future<void> _take(Future<Object?> reply) async {
    final data = (await reply)! as Json;
    recipes = [for (final r in (data['recipes'] as List).cast<Json>()) Recipe.fromJson(r, isShared: true)]..sort((a, b) => plain(a.name).compareTo(plain(b.name)));
    if (!_closed) notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}

/// Quản trị viên xem và sửa kho công thức có sẵn.
class SharedRecipesPage extends StatefulWidget {
  const SharedRecipesPage({super.key, required this.api, required this.store});

  final ApiClient api;
  final HomeStore store;

  @override
  State<SharedRecipesPage> createState() => _SharedRecipesPageState();
}

class _SharedRecipesPageState extends State<SharedRecipesPage> {
  late final _admin = RecipeAdmin(widget.api);
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final _query = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _admin.dispose();
    _query.dispose();
    super.dispose();
  }

  /// Lấy cả danh mục mới nhất: công thức có thể dùng thực phẩm vừa thêm.
  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      await widget.store.refresh();
      await _admin.load();
    } on ApiException catch (e) {
      if (!mounted) return;
      _admin.recipes == null ? setState(() => _error = e.message) : showToastOn(_messenger.currentState!, e.message);
    }
  }

  Future<void> _edit([Recipe? recipe, String name = '']) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final done = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => RecipeEditPage(store: widget.store, recipe: recipe, name: name, admin: _admin)));
    if (done == null || !mounted) return;
    showToastOn(_messenger.currentState!, done);
    widget.store.refreshQuietly().ignore();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_admin, widget.store]),
    builder: (context, _) {
      final all = widget.store.fridge == null ? null : _admin.recipes, q = plain(_query.text);
      final found = [for (final r in all ?? const <Recipe>[]) if (plain(r.name).contains(q)) r];
      return ActionPage(
        messenger: _messenger,
        header: const PageHeader('Công thức có sẵn', subtitle: 'Quản trị viên'),
        action: all != null
            ? PrimaryButton('Thêm công thức', icon: LucideIcons.plus, onPressed: () => _edit(null, found.isEmpty ? _query.text.trim() : ''))
            : _error != null
            ? PrimaryButton('Thử lại', icon: LucideIcons.refreshCw, onPressed: _load)
            : null,
        body: all == null
            ? _error != null
                  ? EmptyState(icon: LucideIcons.wifiOff, title: 'Chưa tải được công thức', message: _error!)
                  : Center(child: Semantics(label: 'Đang tải', child: const CircularProgressIndicator(color: AppColors.green)))
            : RefreshIndicator(
                color: AppColors.green,
                onRefresh: _load,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        child: SearchField(hint: 'Tìm công thức', controller: _query, onChanged: (_) => setState(() {})),
                      ),
                    ),
                    if (found.isNotEmpty)
                      SliverPanel(count: found.length, itemBuilder: (_, i) => _row(found[i]))
                    else
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(32, 24, 32, 0),
                          child: Text(all.isEmpty ? 'Chưa có công thức nào' : 'Không có “${_query.text.trim()}”', textAlign: TextAlign.center, style: AppText.sheetTitle),
                        ),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ],
                ),
              ),
      );
    },
  );

  Widget _row(Recipe r) => ListRow(
    leading: DishTile(widget.store, r),
    title: r.name,
    subtitle: [?r.kind?.label, if (r.homes > 0) '${r.homes} nhà đang nấu' else '${r.ingredients.length} nguyên liệu'].join(' · '),
    trailing: r.hidden ? const Tag('Đang ẩn') : null,
    showChevron: true,
    onTap: () => _edit(r),
  );
}
