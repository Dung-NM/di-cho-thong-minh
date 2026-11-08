import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/catalog.dart';
import '../../ui/buttons.dart';
import '../../ui/food_art.dart';
import '../../ui/headers.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../../ui/states.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import 'category_form.dart';
import 'food_form.dart';
import 'unit_form.dart';

/// Danh mục chung: thực phẩm, loại, đơn vị (FR-16). Chỉ quản trị viên mở được.
class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key, required this.api});

  final ApiClient api;

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  late final _admin = CatalogAdmin(widget.api);
  final _query = TextEditingController();
  int _tab = 0;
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

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      await _admin.load();
    } on ApiException catch (e) {
      if (!mounted) return;
      _admin.catalog == null ? setState(() => _error = e.message) : showToast(context, e.message);
    }
  }

  /// Các biểu mẫu trả về câu báo khi đã xong việc.
  Future<void> _open(Future<String?> Function() form) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final done = await form();
    if (done != null && mounted) showToast(context, done);
  }

  Future<void> _food([Food? food, String name = '']) => _open(() => Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => FoodForm(admin: _admin, food: food, name: name))));
  Future<void> _category([Category? c]) => _open(() => showAppSheet<String>(context, title: c?.name ?? 'Loại mới', child: CategoryForm(admin: _admin, category: c)));
  Future<void> _unit([Unit? u]) => _open(() => showAppSheet<String>(context, title: u == null ? 'Đơn vị mới' : 'Sửa đơn vị', child: UnitForm(admin: _admin, unit: u)));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _admin,
    builder: (context, _) {
      final c = _admin.catalog;
      return Scaffold(
        body: Column(
          children: [
            const PageHeader('Danh mục thực phẩm', subtitle: 'Quản trị viên'),
            Expanded(
              child: c != null
                  ? _content(c)
                  : _error != null
                  ? EmptyState(icon: LucideIcons.wifiOff, title: 'Chưa tải được danh mục', message: _error!)
                  : Center(child: Semantics(label: 'Đang tải', child: const CircularProgressIndicator(color: AppColors.green))),
            ),
          ],
        ),
        bottomNavigationBar: c == null && _error == null
            ? null
            : BottomAction(
                child: SafeArea(
                  top: false,
                  child: c == null
                      ? PrimaryButton('Thử lại', icon: LucideIcons.refreshCw, onPressed: _load)
                      : PrimaryButton(
                          const ['Thêm thực phẩm', 'Thêm loại', 'Thêm đơn vị'][_tab],
                          icon: LucideIcons.plus,
                          onPressed: () => switch (_tab) {
                            // Đang tìm mà không có thì khỏi phải gõ lại tên.
                            0 => _food(null, c.search(_query.text).isEmpty ? _query.text.trim() : ''),
                            1 => _category(),
                            _ => _unit(),
                          },
                        ),
                ),
              ),
      );
    },
  );

  Widget _content(Catalog c) {
    final foods = c.search(_query.text);
    return RefreshIndicator(
      color: AppColors.green,
      onRefresh: _load,
      child: ListView(
        key: PageStorageKey(_tab),
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          SegmentedTabs(labels: const ['Thực phẩm', 'Loại', 'Đơn vị'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
          const SizedBox(height: 12),
          if (_tab == 0) ...[
            SearchField(hint: 'Tìm thực phẩm', controller: _query, onChanged: (_) => setState(() {})),
            const SizedBox(height: 16),
            if (foods.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Column(
                  children: [
                    Text('Không có “${_query.text.trim()}”', textAlign: TextAlign.center, style: AppText.sheetTitle),
                    const SizedBox(height: 12),
                    Text('Bấm Thêm thực phẩm để đưa món này vào danh mục.', textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.muted)),
                  ],
                ),
              )
            else
              Panel(
                children: [
                  for (final f in foods)
                    _row(
                      f,
                      leading: _tile(f.art, c.categoryOf(f.categoryId)),
                      subtitle: '${c.categoryOf(f.categoryId).name} · ${c.unitOf(f.unitId).name}',
                      onTap: () => _food(f),
                    ),
                ],
              ),
          ] else if (_tab == 1)
            Panel(
              children: [for (final x in c.categories) _row(x, leading: _tile(null, x), subtitle: x.shelfLife.summary, onTap: () => _category(x))],
            )
          else
            Panel(
              children: [
                for (final u in c.units)
                  _row(
                    u,
                    leading: ConstrainedBox(constraints: const BoxConstraints(minWidth: 56, maxWidth: 96), child: Text(u.name, style: AppText.section)),
                    title: u.rule,
                    subtitle: u.kind.label,
                    onTap: u.isBase ? null : () => _unit(u),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  static Widget _tile(String? art, Category category) => FoodTile(art ?? category.art ?? FoodArt.fallback, tint: AppColors.tints[category.art] ?? AppColors.neutral);

  static Widget _row(CatalogEntry e, {required Widget leading, required String subtitle, required VoidCallback? onTap, String? title}) => ListRow(
    leading: leading,
    title: title ?? e.name,
    subtitle: subtitle,
    trailing: e.hidden ? const Tag('Đang ẩn') : null,
    showChevron: onTap != null,
    onTap: onTap,
  );
}
