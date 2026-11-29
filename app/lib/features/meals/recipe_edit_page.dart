import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/catalog.dart';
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
import '../food/pick_page.dart';
import 'recipe_admin.dart';

/// Giữ luôn [food]: món có thể biến mất khỏi danh mục trong lúc màn này còn mở.
typedef _Line = ({Food food, double quantity, int unitId});

/// Thêm hoặc sửa công thức (FR-10). Trả về mã công thức khi đã lưu.
class RecipeEditPage extends StatefulWidget {
  const RecipeEditPage({super.key, required this.store, this.recipe, this.copyOf, this.name = '', this.admin});

  final HomeStore store;

  /// Null là thêm mới.
  final Recipe? recipe;

  /// Công thức có sẵn đang chép thành bản của nhà.
  final Recipe? copyOf;

  /// Có thì đang sửa kho công thức có sẵn thay vì công thức của nhà; đóng lại thì trả về câu báo.
  final RecipeAdmin? admin;

  /// Tên điền sẵn cho công thức mới.
  final String name;

  @override
  State<RecipeEditPage> createState() => _RecipeEditPageState();
}

class _RecipeEditPageState extends State<RecipeEditPage> with FormSubmit {
  final _name = TextEditingController(), _steps = TextEditingController();
  final _scroll = ScrollController();
  final _ingredientsKey = GlobalKey();
  final _request = RequestKey();

  /// Bản trên máy chủ mà màn này đang sửa.
  Recipe? _base;
  int _servings = kUsualServings;
  DishKind? _kind;
  List<_Line> _lines = const [];
  late Object _saved;

  HomeStore get _store => widget.store;
  Catalog get _catalog => _store.fridge!.catalog;

  @override
  void initState() {
    super.initState();
    _name.text = widget.name;
    if (widget.recipe case final r?) _load(r);
    if (widget.copyOf case final r?) _fill(r);
    _saved = _content;
    for (final c in [_name, _steps]) {
      c.addListener(() => setState(() {})); // để biết đã ghi gì chưa khi bấm quay lại
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _steps.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _load(Recipe r) {
    _base = r;
    _fill(r);
    _saved = _content;
  }

  void _fill(Recipe r) {
    _name.text = r.name;
    _steps.text = r.steps;
    _servings = r.servings;
    _kind = r.kind;
    _lines = [for (final i in r.ingredients) (food: _catalog.foodOf(i.foodId), quantity: i.quantity, unitId: i.unitId)];
  }

  Object get _content => (_name.text, _steps.text, _servings, _kind, [for (final l in _lines) '${l.food.id} ${l.quantity} ${l.unitId}'].join(','));

  /// Món vừa bị ẩn khỏi danh mục thì máy chủ không nhận, trừ khi công thức vốn đã có nó.
  bool _isGone(Food food) => !(_base?.ingredients.any((i) => i.foodId == food.id) ?? false) && !_catalog.foods.any((f) => f.id == food.id && !f.hidden);

  // ---------- Nguyên liệu ----------

  void _setLines(List<_Line> lines) {
    clearError('ingredients');
    setState(() => _lines = lines);
  }

  Future<void> _addLines() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final taken = {for (final l in _lines) l.food.id};
    await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => PickPage(
          store: _store,
          title: 'Thêm nguyên liệu',
          search: 'Tìm thực phẩm',
          action: (n) => 'Thêm $n nguyên liệu',
          unsaved: (n) => 'Bạn đã chọn $n nguyên liệu mà chưa thêm vào công thức.',
          taken: taken,
          sharedOnly: widget.admin != null,
          start: (food) => (quantity: _catalog.unitOf(food.unitId).firstAmount, unitId: food.unitId, place: food.place),
          hint: (food, start) => taken.contains(food.id) ? 'Đã có trong công thức' : '${formatNumber(start.quantity)} ${_catalog.unitOf(start.unitId).name}',
          save: (picks, _) async => _setLines([..._lines, for (final MapEntry(:key, :value) in picks.entries) (food: _catalog.foodOf(key), quantity: value.quantity, unitId: value.unitId)]),
          done: (n) => 'Đã thêm $n nguyên liệu',
        ),
      ),
    );
  }

  Future<void> _editLine(int index) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final old = _lines[index];
    final done = await showAppSheet<_IngredientResult>(context, title: old.food.name, child: _IngredientSheet(catalog: _catalog, line: old));
    if (done == null || !mounted) return;
    _setLines([for (final (i, l) in _lines.indexed) if (i != index) l else if (done.amount case final a?) (food: l.food, quantity: a.quantity, unitId: a.unitId)]);
  }

  // ---------- Lưu ----------

  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    Recipe? changed;
    await submit({'name': checkFilled(_name.text, 'Đặt tên cho món'), 'ingredients': _lines.isEmpty ? 'Thêm ít nhất một nguyên liệu' : null, 'steps': null}, () async {
      try {
        final draft = (name: _name.text, servings: _servings, steps: _steps.text, kind: _kind, ingredients: [for (final l in _lines) Ingredient(foodId: l.food.id, quantity: l.quantity, unitId: l.unitId)]);
        if (widget.admin case final admin?) {
          await admin.save(_base, draft);
          return close('Đã lưu ${_name.text.trim()}');
        }
        close(await _store.saveRecipe(_base, draft, _request));
      } on ApiException catch (e) {
        if (!mounted) return;
        if (e.code == 'changed' && (changed = widget.admin == null ? _store.recipeOf(_base!.id) : widget.admin!.recipeOf(_base!.id)) != null) return; // hỏi sau, khi nút đã thôi quay
        if (e.code == 'recipe_gone') {
          setState(() => _base = null);
          throw const ApiException('Công thức này vừa bị xóa ở máy khác. Bấm Lưu công thức lần nữa để lưu thành công thức mới.');
        }
        rethrow;
      }
    });
    if (changed case final now? when mounted) await _onChanged(now);
    // Đưa ô có lỗi đầu tiên vào tầm nhìn.
    if (!mounted) return;
    final ingredients = _ingredientsKey.currentContext;
    if (formError != null || errors.containsKey('name')) {
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } else if (errors.containsKey('ingredients') && ingredients != null && ingredients.mounted) {
      await Scrollable.ensureVisible(ingredients, alignment: 0.2);
    }
  }

  /// Người khác vừa sửa cùng công thức: không tự ghi đè, cũng không tự bỏ phần đang ghi.
  Future<void> _onChanged(Recipe now) async {
    final useNew = await confirmSheet(
      context,
      title: 'Có người vừa sửa công thức này',
      message: 'Xem bản mới thì phần bạn vừa ghi ở đây sẽ mất.',
      confirm: 'Xem bản mới',
      cancel: 'Giữ phần tôi ghi',
    );
    if (!mounted) return;
    setState(() {
      if (useNew) return _load(now);
      _base = now;
      formError = 'Công thức này vừa được sửa ở máy khác. Bấm Lưu công thức lần nữa thì bản của bạn thay bản đó.';
    });
  }

  Future<void> _askLeave() async {
    final leave = await confirmSheet(
      context,
      title: 'Bỏ phần vừa ghi?',
      message: _base == null ? 'Công thức này chưa được lưu.' : 'Những chỗ bạn vừa sửa chưa được lưu.',
      confirm: 'Bỏ và quay lại',
      cancel: 'Ghi tiếp',
      danger: true,
    );
    if (leave) close();
  }

  // ---------- Quản trị viên ----------

  Future<void> _adminDo(Future<void> Function() run, String done) => submit({}, () async {
    await run();
    close(done);
  });

  Future<void> _adminRemove(Recipe r) async {
    final yes = await confirmSheet(context, title: 'Xóa ${r.name}?', message: 'Chưa có nhà nào dùng công thức này. Xóa rồi thì không lấy lại được.', confirm: 'Xóa hẳn', cancel: 'Giữ lại', danger: true);
    if (yes && mounted) await _adminDo(() => widget.admin!.remove(r), 'Đã xóa ${r.name}');
  }

  List<Widget> _adminActions(Recipe r) => [
    const SizedBox(height: 20),
    SecondaryButton(
      r.hidden ? 'Hiện lại' : 'Ẩn công thức này',
      onPressed: busy ? null : () => _adminDo(() => widget.admin!.setHidden(r, !r.hidden), r.hidden ? 'Đã hiện lại ${r.name}' : 'Đã ẩn, nhà nào đang xếp món này vẫn giữ nguyên'),
    ),
    const SizedBox(height: 8),
    if (r.inUse)
      Text('Đang có nhà dùng công thức này nên chỉ ẩn, không xóa.', style: AppText.small)
    else
      SecondaryButton('Xóa công thức này', icon: LucideIcons.trash2, color: AppColors.danger, onPressed: busy ? null : () => _adminRemove(r)),
  ];

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _content == _saved || busy,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _askLeave();
    },
    child: ListenableBuilder(
      listenable: _store,
      builder: (context, _) => FormPage(
        title: widget.recipe == null ? 'Công thức mới' : 'Sửa công thức',
        subtitle: widget.admin != null ? 'Mọi nhà đều thấy' : widget.copyOf != null ? 'Lưu thành bản của nhà' : null,
        controller: _scroll,
        action: PrimaryButton('Lưu công thức', busy: busy, onPressed: _save),
        children: [
          ...formErrorBox,
          LabeledField(
            label: 'Tên món',
            hint: 'Ví dụ: Canh chua cá lóc',
            controller: _name,
            error: errors['name'],
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => clearError('name'),
          ),
          const SizedBox(height: 14),
          PeopleLine(label: 'Công thức cho', value: _servings, onChanged: (n) => setState(() => _servings = n)),
          const SizedBox(height: 14),
          ChoiceGroup<DishKind>(
            label: 'Loại món',
            options: {for (final k in DishKind.values) k: k.label},
            selected: _kind,
            onChanged: (k) => setState(() => _kind = k == _kind ? null : k), // bấm lần nữa là bỏ chọn
          ),
          const SizedBox(height: 18),
          Semantics(key: _ingredientsKey, header: true, child: Text('Nguyên liệu', style: AppText.section)),
          const SizedBox(height: 8),
          Panel(children: [for (var i = 0; i < _lines.length; i++) _row(i), _addButton()]),
          if (errors['ingredients'] case final e?) FieldError(e),
          const SizedBox(height: 18),
          LabeledField(
            label: 'Cách nấu',
            hint: 'Mỗi bước một dòng',
            controller: _steps,
            error: errors['steps'],
            minLines: 5,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => clearError('steps'),
          ),
          if (widget.admin != null) if (_base case final r?) ..._adminActions(r),
        ],
      ),
    ),
  );

  Widget _row(int index) {
    final line = _lines[index];
    return ListRow(
      leading: CatalogTile(_catalog, line.food),
      title: line.food.name,
      detail: _isGone(line.food) ? Text('Không còn trong danh mục, bạn bỏ món này ra nhé', style: AppText.small.copyWith(color: AppColors.danger)) : null,
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 130),
        child: Text('${formatNumber(line.quantity)} ${_catalog.unitOf(line.unitId).name}', textAlign: TextAlign.end, style: AppText.rowTitle),
      ),
      showChevron: true,
      onTap: () => _editLine(index),
    );
  }

  Widget _addButton() => InkWell(
    onTap: _addLines,
    child: Semantics(
      button: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(LucideIcons.plus, size: 20, color: AppColors.green),
            const SizedBox(width: 8),
            Flexible(child: Text('Thêm nguyên liệu', style: AppText.button.copyWith(color: AppColors.green))),
          ],
        ),
      ),
    ),
  );
}

/// [amount] null là bỏ nguyên liệu này ra.
typedef _IngredientResult = ({({double quantity, int unitId})? amount});

class _IngredientSheet extends StatefulWidget {
  const _IngredientSheet({required this.catalog, required this.line});

  final Catalog catalog;
  final _Line line;

  @override
  State<_IngredientSheet> createState() => _IngredientSheetState();
}

class _IngredientSheetState extends State<_IngredientSheet> {
  late final _amount = AmountEditor(widget.catalog, widget.line.food, widget.line.quantity, widget.line.unitId);
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    setState(() => _error = _amount.error);
    if (_error == null) Navigator.of(context).pop<_IngredientResult>((amount: (quantity: _amount.quantity!, unitId: _amount.unitId)));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AmountFields(_amount, error: _error, keepUnitId: widget.line.unitId, onChanged: () => setState(() => _error = null)),
      const SizedBox(height: 20),
      PrimaryButton('Lưu', onPressed: _save),
      const SizedBox(height: 8),
      SecondaryButton('Bỏ khỏi công thức', icon: LucideIcons.trash2, color: AppColors.danger, onPressed: () => Navigator.of(context).pop<_IngredientResult>((amount: null))),
    ],
  );
}
