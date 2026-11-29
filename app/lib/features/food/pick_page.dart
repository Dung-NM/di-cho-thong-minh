import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/catalog.dart';
import '../../data/fridge.dart';
import '../../data/home_store.dart';
import '../../data/request_id.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/form.dart';
import '../../ui/headers.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import 'food_tile.dart';
import 'new_food_sheet.dart';

/// Chọn nhiều món một lần (FR-20), dùng cho cất vào tủ và thêm vào danh sách mua. Trả về câu báo khi xong.
class PickPage extends StatefulWidget {
  const PickPage({super.key, required this.store, required this.title, required this.action, required this.unsaved, required this.hint, required this.save, required this.done, this.search = 'Tìm món', this.taken = const {}, this.start, this.sharedOnly = false});

  final HomeStore store;
  final String title;

  /// Chữ trên nút, ví dụ "Cất 3 món vào tủ".
  final String Function(int count) action;

  /// Hỏi lại khi quay về mà chưa lưu.
  final String Function(int count) unsaved;

  /// Dòng nhỏ dưới tên món.
  final String? Function(Food food, Portion start) hint;

  /// Mã đi kèm giữ nguyên khi gửi lại cùng các món đó.
  final Future<void> Function(Map<int, Portion> picks, String requestId) save;
  final String Function(int count) done;

  /// Chữ mờ trong ô tìm.
  final String search;

  /// Những món đã có nên không chọn thêm được nữa.
  final Set<int> taken;

  /// Lượng điền sẵn; mặc định theo lần mua trước.
  final Portion Function(Food food)? start;

  /// Chỉ cho chọn món trong danh mục chung, không thêm món riêng của nhà.
  final bool sharedOnly;

  @override
  State<PickPage> createState() => _PickPageState();
}

class _PickPageState extends State<PickPage> with FormSubmit {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final _query = TextEditingController();
  final _scroll = ScrollController();

  /// Null là mục Hay mua.
  int? _category;
  final _picks = <int, Portion>{};

  /// Còn nguyên các món đã chọn thì gửi lại cùng một mã.
  String _requestId = newRequestId();

  Fridge get _fridge => widget.store.fridge!;
  Portion _startOf(Food food) => widget.start?.call(food) ?? _fridge.startOf(food);

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _pick(Food food, Portion portion, double? quantity) => setState(() {
    quantity == null ? _picks.remove(food.id) : _picks[food.id] = (quantity: quantity, unitId: portion.unitId, place: portion.place);
    _requestId = newRequestId();
    formError = null;
  });

  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final count = _picks.length;
    await submit({}, () async {
      await widget.save(_picks, _requestId);
      close(widget.done(count));
    });
    if (!mounted || formError == null) return;
    // Món vừa bị ẩn khỏi danh mục thì bỏ khỏi phần đã chọn, giữ lại các món còn lại.
    final open = {for (final f in _fridge.catalog.foods) if (!f.hidden) f.id};
    if (_picks.keys.any((id) => !open.contains(id))) {
      setState(() {
        _picks.removeWhere((id, _) => !open.contains(id));
        _requestId = newRequestId();
      });
    }
    if (_scroll.hasClients) _scroll.jumpTo(0); // lỗi hiện ở đầu danh sách
  }

  Future<void> _addNew(String name) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final added = await showAppSheet<({Food food, bool existed})>(
      context,
      title: 'Thêm $name',
      child: NewFoodSheet(store: widget.store, name: name, categoryId: _category),
    );
    if (added == null || !mounted) return;
    final (:food, :existed) = added;
    _query.clear();
    _category = food.categoryId;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (widget.taken.contains(food.id)) return setState(() {});
    final start = _startOf(food);
    _pick(food, start, _picks[food.id]?.quantity ?? start.quantity);
    showToastOn(_messenger.currentState!, existed ? '${food.name} đã có sẵn, đã chọn cho bạn' : 'Đã thêm ${food.name}, chỉ nhà mình thấy');
  }

  Future<void> _askLeave() async {
    final leave = await confirmSheet(
      context,
      title: 'Bỏ các món đã chọn?',
      message: widget.unsaved(_picks.length),
      confirm: 'Bỏ và quay lại',
      cancel: 'Chọn tiếp',
      danger: true,
    );
    if (leave) close();
  }

  /// Món vừa thêm đứng đầu loại của nó để thấy ngay.
  List<Food> _foods() => [for (final f in _choices()) if (!widget.sharedOnly || !f.isPrivate) f];

  List<Food> _choices() {
    final c = _fridge.catalog;
    if (plain(_query.text).isNotEmpty) return [for (final f in c.search(_query.text)) if (!f.hidden) f];
    if (_category == null) return _fridge.usual;
    final list = [for (final f in c.foods) if (!f.hidden && f.categoryId == _category) f];
    return [...list.where((f) => f.isPrivate), ...list.where((f) => !f.isPrivate)];
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _picks.isEmpty || busy,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _askLeave();
    },
    child: ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final foods = _foods();
        final text = _query.text.trim();
        final searching = plain(text).isNotEmpty;
        final name = text.isEmpty ? '' : text.characters.first.toUpperCase() + text.characters.skip(1).string;
        return ActionPage(
          messenger: _messenger,
          header: PageHeader(widget.title),
          action: PrimaryButton(
            _picks.isEmpty ? 'Chạm vào món để chọn' : widget.action(_picks.length),
            busy: busy,
            onPressed: _picks.isEmpty ? null : _save,
          ),
          body: CustomScrollView(
            controller: _scroll,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    children: [
                      ...formErrorBox,
                      SearchField(hint: widget.search, controller: _query, onChanged: (_) => setState(() {})),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: ChoiceRow<int?>(
                  options: {null: 'Hay mua', for (final c in _fridge.catalog.categories) if (!c.hidden) c.id: c.name},
                  isSelected: (id) => !searching && id == _category,
                  onChanged: (id) => setState(() {
                    _query.clear();
                    _category = id;
                  }),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
              if (foods.isNotEmpty) SliverPanel(count: foods.length, itemBuilder: (_, i) => _row(foods[i])) else SliverToBoxAdapter(child: _nothing(searching ? text : null)),
              if (searching && !widget.sharedOnly && !foods.any((f) => plain(f.name) == plain(text)))
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: SecondaryButton('Thêm “$name”', icon: LucideIcons.plus, color: AppColors.green, onPressed: () => _addNew(name)),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ),
        );
      },
    ),
  );

  Widget _nothing(String? text) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 24, 32, 0),
    child: Column(
      children: [
        Text(text == null ? 'Loại này chưa có món nào' : 'Không có “$text”', textAlign: TextAlign.center, style: AppText.sheetTitle),
        const SizedBox(height: 12),
        Text(
          widget.sharedOnly
              ? 'Thêm món này vào danh mục thực phẩm trước, rồi quay lại chọn.'
              : text == null
              ? 'Gõ tên món vào ô tìm để thêm món mới.'
              : 'Danh mục chưa có món này. Bạn thêm được ngay, chỉ nhà mình thấy.',
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(color: AppColors.muted),
        ),
      ],
    ),
  );

  Widget _row(Food food) {
    final c = _fridge.catalog;
    final picked = _picks[food.id];
    final start = picked ?? _startOf(food), taken = widget.taken.contains(food.id);
    final unit = c.unitOf(start.unitId);
    final stepper = picked == null
        ? null
        : QuantityStepper(
            value: '${formatNumber(picked.quantity)} ${unit.name}',
            minValueWidth: 58,
            minusLabel: 'Giảm ${food.name}',
            plusLabel: 'Tăng ${food.name}',
            onMinus: () => _pick(food, picked, unit.down(picked.quantity)), // hết nấc thì bỏ chọn
            onPlus: () => _pick(food, picked, unit.up(picked.quantity)),
          );
    // Chữ to hoặc máy hẹp thì nút cộng trừ xuống dòng dưới, nhường chỗ cho tên món.
    final tight = MediaQuery.textScalerOf(context).scale(10) > 11.5 || MediaQuery.sizeOf(context).width < 360;
    void add() => _pick(food, start, start.quantity);
    return ListRow(
      leading: CatalogTile(c, food),
      title: food.name,
      subtitle: widget.hint(food, start),
      selected: picked != null,
      onTap: picked == null && !taken ? add : null,
      trailing: taken
          ? null
          : picked == null
          ? AppIconButton.add(label: 'Thêm ${food.name}', onPressed: add)
          : tight
          ? null
          : ConstrainedBox(constraints: const BoxConstraints(maxWidth: 190), child: stepper),
      below: tight && stepper != null ? Align(alignment: Alignment.centerRight, child: stepper) : null,
    );
  }
}
