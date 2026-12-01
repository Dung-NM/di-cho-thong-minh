import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/catalog.dart';
import '../../data/cooking.dart';
import '../../data/fridge.dart';
import '../../data/home_store.dart';
import '../../data/meals.dart';
import '../../data/request_id.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../../ui/tokens.dart';
import '../food/amount_editor.dart';
import '../food/food_tile.dart';
import '../food/storage_editor.dart';
import '../outcome.dart';

/// Nấu xong: xem lại từng món sẽ trừ khỏi tủ (FR-14), cất phần còn thừa (FR-25). Trả về [Outcome].
class CookPage extends StatefulWidget {
  const CookPage({super.key, required this.store, required this.recipe, required this.today, required this.servings, this.meal});

  final HomeStore store;
  final Recipe recipe;
  final DateTime today;
  final int servings;

  /// Bữa đang nấu. Không có mà hôm nay kế hoạch có đúng món này thì tính là nấu bữa đó.
  final Meal? meal;

  @override
  State<CookPage> createState() => _CookPageState();
}

class _CookPageState extends State<CookPage> with FormSubmit {
  final _scroll = ScrollController();
  final _request = RequestKey();
  late final Meal? _meal = widget.meal ?? _store.meals.where((m) => m.recipeId == widget.recipe.id && m.day == widget.today && !m.cooked).firstOrNull;
  late int _servings = widget.servings;

  /// Lượng người dùng tự sửa, theo mã thực phẩm và đơn vị đang trừ.
  final _amounts = <({int foodId, int unitId}), double>{};

  int _left = 0;
  late final _storage = StorageEditor(kLeftoverLife, today: widget.today, place: Place.cool, expiresOn: estimateExpiry(kLeftoverLife, Place.cool, widget.today), estimated: true);

  HomeStore get _store => widget.store;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _change(VoidCallback change) => setState(() {
    change();
    formError = null;
  });

  static ({int foodId, int unitId}) _keyOf(CookLine l) => (foodId: l.food.id, unitId: l.unit.id);

  /// Tủ có thể vừa vơi sau khi người dùng sửa số.
  double _amountOf(CookLine l) => (_amounts[_keyOf(l)] ?? l.take).clamp(0, l.stock).toDouble();

  Future<void> _edit(CookLine l) async {
    final amount = await showAppSheet<double>(context, title: 'Đã dùng ${l.food.name}', child: _AmountSheet(catalog: _store.fridge!.catalog, line: l, amount: _amountOf(l)));
    if (amount != null && mounted) _change(() => _amounts[_keyOf(l)] = amount);
  }

  Future<void> _save(List<CookLine> lines) async {
    final taken = [for (final l in lines) if (_amountOf(l) > 0) Ingredient(foodId: l.food.id, quantity: _amountOf(l), unitId: l.unit.id)];
    await submit({}, () async {
      final id = await _store.cook(
        recipeId: widget.recipe.id,
        meal: _meal,
        servings: _servings,
        lines: taken,
        leftover: _left == 0 ? null : (servings: _left, place: _storage.place, expiresOn: _storage.expiresOn!, estimated: _storage.estimated),
        request: _request,
      );
      final did = [if (taken.isNotEmpty) 'đã trừ ${taken.length} món', if (_left > 0) 'cất $_left phần'];
      close(Outcome('${widget.recipe.name}: ${did.isEmpty ? 'đã nấu' : did.join(', ')}', undo: () => _store.undoCook(id), undone: 'Đã hoàn tác, đồ trong tủ về như trước'));
    });
    if (mounted && formError != null && _scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _store,
    builder: (context, _) {
      final (:lines, :missing) = cookLines(widget.recipe, _servings, _store.fridge!, widget.today);
      final count = lines.where((l) => _amountOf(l) > 0).length;
      return FormPage(
        title: 'Đã nấu xong',
        subtitle: widget.recipe.name,
        controller: _scroll,
        action: PrimaryButton(count == 0 ? 'Ghi là đã nấu' : 'Trừ $count món khỏi tủ', busy: busy, onPressed: () => _save(lines)),
        children: [
          ...formErrorBox,
          PeopleLine(label: 'Đã nấu cho', value: _servings, onChanged: (n) => _change(() {
            _servings = n;
            _amounts.clear(); // số người đổi thì tính lại từ công thức
            if (_left > n) _left = n;
          })),
          const SizedBox(height: 16),
          Semantics(header: true, child: Text('Trừ khỏi tủ', style: AppText.section)),
          const SizedBox(height: 8),
          if (lines.isEmpty) Text('Tủ không ghi món nào của công thức này nên không có gì để trừ.', style: AppText.body.copyWith(color: AppColors.muted)) else Panel(children: [for (final l in lines) _row(l)]),
          if (missing.isNotEmpty && lines.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Tủ không ghi: ${missing.map((f) => f.name).join(', ')}.', style: AppText.small),
          ],
          const SizedBox(height: 20),
          Semantics(header: true, child: Text('Còn thừa', style: AppText.section)),
          const SizedBox(height: 8),
          Panel(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SettingLine(
                      label: 'Cất lại',
                      child: QuantityStepper(
                        value: _left == 0 ? 'Không' : '$_left phần',
                        minusLabel: 'Bớt một phần',
                        plusLabel: 'Thêm một phần',
                        onMinus: _left > 0 ? () => _change(() => _left--) : null,
                        onPlus: _left < _servings ? () => _change(() => _left++) : null,
                      ),
                    ),
                    if (_left > 0) ...[
                      const SizedBox(height: 10),
                      StorageFields(_storage, places: const [Place.cool, Place.freezer], mustExpire: true, onChanged: () => setState(() {})),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      );
    },
  );

  Widget _row(CookLine l) {
    final amount = _amountOf(l), name = l.unit.name;
    return ListRow(
      leading: CatalogTile(_store.fridge!.catalog, l.food),
      title: l.food.name,
      detail: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Cần ${formatNumber(l.need)} ${l.needUnit.name}, tủ còn ${formatNumber(l.stock)} $name', style: AppText.small),
          if (l.mismatched && amount == 0) Text('Khác đơn vị, chạm để ghi đã dùng bao nhiêu', style: AppText.small.copyWith(fontWeight: FontWeight.w600, color: AppColors.warning)),
        ],
      ),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 110),
        child: Text(amount == 0 ? 'Không trừ' : '−${formatNumber(amount)} $name', textAlign: TextAlign.end, style: AppText.rowTitle.copyWith(color: amount == 0 ? AppColors.muted : AppColors.ink)),
      ),
      showChevron: true,
      onTap: busy ? null : () => _edit(l),
    );
  }
}

/// Sửa lượng đã dùng của một món. Trả về 0 khi không muốn trừ.
class _AmountSheet extends StatefulWidget {
  const _AmountSheet({required this.catalog, required this.line, required this.amount});

  final Catalog catalog;
  final CookLine line;
  final double amount;

  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
  late final _editor = AmountEditor(widget.catalog, widget.line.food, widget.amount > 0 ? widget.amount : widget.line.stock, widget.line.unit.id);
  String? _error;

  @override
  void dispose() {
    _editor.dispose();
    super.dispose();
  }

  void _done() {
    final q = _editor.quantity;
    if (q == null || q > widget.line.stock) return setState(() => _error = _editor.error ?? 'Tủ chỉ còn ${formatNumber(widget.line.stock)} ${widget.line.unit.name}');
    Navigator.of(context).pop(q);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AmountLine(_editor, label: 'Trừ khỏi tủ', error: _error, onChanged: () => setState(() => _error = null)),
      const SizedBox(height: 20),
      PrimaryButton('Xong', onPressed: _done),
      const SizedBox(height: 8),
      SecondaryButton('Không trừ món này', icon: LucideIcons.x, onPressed: () => Navigator.of(context).pop(0.0)),
    ],
  );
}
