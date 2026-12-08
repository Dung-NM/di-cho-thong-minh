import 'package:material_ui/material_ui.dart';

import '../../data/catalog.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/tokens.dart';
import 'entry_actions.dart';
import 'ladder.dart';
import 'shelf_life_editor.dart';
import 'tip_field.dart';

class FoodForm extends StatefulWidget {
  const FoodForm({super.key, required this.admin, this.food, this.name = ''});

  final CatalogAdmin admin;
  final Food? food;

  /// Tên điền sẵn khi thêm món.
  final String name;

  @override
  State<FoodForm> createState() => _FoodFormState();
}

class _FoodFormState extends State<FoodForm> with FormSubmit, CatalogForm {
  late final _name = TextEditingController(text: widget.food?.name ?? widget.name);
  late final _tip = TextEditingController(text: widget.food?.tip);
  final _scroll = ScrollController();
  late final Catalog _catalog = widget.admin.catalog!;

  // Mục đang ẩn chỉ còn hiện khi chính món này đang dùng nó.
  late final _categories = [for (final c in _catalog.categories) if (!c.hidden || c.id == widget.food?.categoryId) c];
  late final _units = [for (final u in _catalog.units) if (!u.hidden || u.id == widget.food?.unitId) u];

  late int? _categoryId = widget.food?.categoryId ?? _categories.firstOrNull?.id;
  late int? _unitId = widget.food?.unitId ?? _units.firstOrNull?.id;
  late ShelfLife? _own = widget.food?.own;

  /// Quy đổi theo từng đơn vị, để bấm qua lại giữa các đơn vị không mất số đã nhập.
  late final Map<int, Conversion> _conversions = {...?widget.food?.conversions};

  @override
  CatalogAdmin get admin => widget.admin;

  @override
  void dispose() {
    _name.dispose();
    _tip.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final c = _conversions[_unitId];
    await perform(
      {'name': checkFilled(_name.text, 'Nhập tên thực phẩm')},
      () => admin.save('foods', widget.food?.id, {
        'name': _name.text,
        'categoryId': _categoryId,
        'unitId': _unitId,
        'conversion': c == null ? null : {'kind': c.kind.name, 'factor': c.factor},
        'own': _own?.toJson(),
        'tip': _tip.text,
      }),
      'Đã lưu ${_name.text.trim()}',
    );
  }

  /// Lỗi hiện ở đầu trang, mà nút Lưu ở cuối: cuộn lên để người dùng thấy.
  @override
  Future<void> perform(Map<String, String?> check, Future<void> Function() run, String done) async {
    await super.perform(check, run, done);
    if (mounted && (errors.isNotEmpty || formError != null) && _scroll.hasClients) {
      await _scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unit = _unitId == null ? null : _catalog.unitOf(_unitId!);
    final category = _categoryId == null ? null : _catalog.categoryOf(_categoryId!);
    return FormPage(
      title: widget.food == null ? 'Thực phẩm mới' : 'Sửa thực phẩm',
      controller: _scroll,
      action: PrimaryButton('Lưu', busy: busy, onPressed: _save),
      children: [
        ...formErrorBox,
        LabeledField(
          label: 'Tên thực phẩm',
          controller: _name,
          error: errors['name'],
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => clearError('name'),
        ),
        const SizedBox(height: 18),
        ChoiceGroup(label: 'Loại', options: {for (final c in _categories) c.id: c.name}, selected: _categoryId, onChanged: (id) => setState(() => _categoryId = id)),
        const SizedBox(height: 18),
        ChoiceGroup(label: 'Đơn vị hay dùng', options: {for (final u in _units) u.id: u.name}, selected: _unitId, onChanged: (id) => setState(() => _unitId = id)),
        if (unit != null && unit.kind == UnitKind.count) ...[const SizedBox(height: 18), _conversion(unit)],
        const SizedBox(height: 10),
        SettingLine(
          label: 'Số ngày bảo quản',
          child: Transform.translate(
            offset: const Offset(8, 0),
            child: LinkButton(
              _own == null ? 'Đặt riêng' : 'Theo loại',
              // Bắt đầu từ số của loại cho đỡ phải nhập lại.
              onPressed: () => setState(() => _own = _own == null ? category?.shelfLife ?? const ShelfLife() : null),
            ),
          ),
        ),
        if (_own case final own?)
          ShelfLifeEditor(value: own, onChanged: (v) => setState(() => _own = v))
        else if (category != null)
          Text('Theo loại ${category.name}: ${category.shelfLife.describe()}', style: AppText.small),
        const SizedBox(height: 18),
        TipField(_tip, error: errors['tip'], helper: category?.tip == null ? null : 'Để trống thì theo loại: ${category!.tip}', onChanged: () => clearError('tip')),
        const SizedBox(height: 10),
        if (widget.food case final f?) ...actionsFor(f, 'thực phẩm'),
      ],
    );
  }

  Widget _conversion(Unit unit) {
    final c = _conversions[unit.id];
    final kind = c?.kind ?? UnitKind.mass;
    void set(int? factor) => setState(() => factor == null ? _conversions.remove(unit.id) : _conversions[unit.id] = (kind: kind, factor: factor.toDouble()));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingLine(
          label: '1 ${unit.name} bằng khoảng',
          child: QuantityStepper(
            value: c == null ? 'Chưa đặt' : '${formatNumber(c.factor)} ${kind.base}',
            minusLabel: 'Giảm lượng quy đổi',
            plusLabel: 'Tăng lượng quy đổi',
            onMinus: c == null ? null : () => set(Ladder.amount.down(c.factor)),
            onPlus: () => set(Ladder.amount.up(c?.factor ?? 0)),
          ),
        ),
        const SizedBox(height: 4),
        Text('Để app cộng trừ được khi công thức ghi ${kind == UnitKind.volume ? 'ml' : 'gam'}.', style: AppText.small),
        if (c != null)
          Transform.translate(
            offset: const Offset(-8, 0),
            child: LinkButton(
              kind == UnitKind.volume ? 'Tính bằng g' : 'Tính bằng ml',
              onPressed: () => setState(() => _conversions[unit.id] = (kind: kind == UnitKind.volume ? UnitKind.mass : UnitKind.volume, factor: c.factor)),
            ),
          ),
      ],
    );
  }
}
