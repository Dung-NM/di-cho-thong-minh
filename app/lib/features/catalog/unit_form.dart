import 'package:material_ui/material_ui.dart';

import '../../data/catalog.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/tokens.dart';
import 'entry_actions.dart';

class UnitForm extends StatefulWidget {
  const UnitForm({super.key, required this.admin, this.unit});

  final CatalogAdmin admin;
  final Unit? unit;

  @override
  State<UnitForm> createState() => _UnitFormState();
}

class _UnitFormState extends State<UnitForm> with FormSubmit, CatalogForm {
  late final _name = TextEditingController(text: widget.unit?.name);
  late final _factor = TextEditingController(text: widget.unit?.factor == null ? '' : formatNumber(widget.unit!.factor!));
  late UnitKind _kind = widget.unit?.kind ?? UnitKind.count;

  /// Đang được dùng thì khóa kiểu và hệ số, để số lượng đã nhập không tự sai.
  late final _locked = widget.unit?.inUse ?? false;

  @override
  CatalogAdmin get admin => widget.admin;

  @override
  void dispose() {
    _name.dispose();
    _factor.dispose();
    super.dispose();
  }

  Future<void> _save() {
    final factor = _locked ? widget.unit!.factor : parseNumber(_factor.text);
    return perform(
      {
        'name': checkFilled(_name.text, 'Nhập tên đơn vị'),
        'factor': _kind == UnitKind.count || (factor ?? 0) > 0 ? null : 'Nhập một số lớn hơn 0, ví dụ 1.000',
      },
      () => admin.save('units', widget.unit?.id, {'name': _name.text, 'kind': _kind.name, if (_kind != UnitKind.count) 'factor': factor}),
      'Đã lưu đơn vị ${_name.text.trim()}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final typed = parseNumber(_factor.text);
    final name = _name.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...formErrorBox,
        LabeledField(
          label: 'Tên đơn vị',
          hint: 'Ví dụ: vỉ',
          controller: _name,
          error: errors['name'],
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() => clearError('name')),
        ),
        const SizedBox(height: 16),
        if (_locked)
          Text('${widget.unit!.kind.label} · ${widget.unit!.rule}\nĐang được dùng nên chỉ đổi được tên.', style: AppText.small)
        else ...[
          ChoiceGroup(label: 'Kiểu', options: {for (final k in UnitKind.values) k: k.label}, selected: _kind, onChanged: (k) => setState(() => _kind = k)),
          const SizedBox(height: 16),
          if (_kind == UnitKind.count)
            Text('Đơn vị đếm được quy đổi riêng ở từng thực phẩm.', style: AppText.small)
          else
            LabeledField(
              label: '1 đơn vị bằng bao nhiêu ${_kind.base}',
              hint: '1.000',
              // Đọc lại số vừa gõ để thấy ngay nếu nhầm dấu chấm với dấu phẩy.
              helper: typed == null || typed <= 0 ? null : '1 ${name.isEmpty ? 'đơn vị' : name} = ${formatNumber(typed)} ${_kind.base}',
              controller: _factor,
              error: errors['factor'],
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => clearError('factor')),
            ),
        ],
        const SizedBox(height: 16),
        PrimaryButton('Lưu', busy: busy, onPressed: _save),
        if (widget.unit case final u?) ...actionsFor(u, 'đơn vị'),
      ],
    );
  }
}
