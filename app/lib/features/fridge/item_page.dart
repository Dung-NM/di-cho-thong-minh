import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/catalog.dart';
import '../../data/dates.dart';
import '../../data/fridge.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../../ui/tokens.dart';

/// Kết quả khi đóng màn sửa: câu báo, và mã hoàn tác nếu món vừa được lấy ra.
typedef ItemDone = ({String message, String name, int? undoId});

/// Sửa một món trong tủ hoặc lấy nó ra (FR-07).
class ItemPage extends StatefulWidget {
  const ItemPage({super.key, required this.store, required this.item, required this.today});

  final FridgeStore store;
  final FridgeItem item;
  final DateTime today;

  @override
  State<ItemPage> createState() => _ItemPageState();
}

class _ItemPageState extends State<ItemPage> with FormSubmit {
  final _amount = TextEditingController();
  late FridgeItem _item;

  /// Số người dùng nhập và đơn vị lúc nhập. Đổi đơn vị luôn tính từ đây nên đổi qua lại không lệch số.
  late ({double quantity, int unitId}) _typed;
  late int _unitId;
  late Place _place;
  late DateTime? _expiresOn;
  late bool _estimated;

  /// Người dùng vừa bấm Không ghi hạn, nên đổi nơi cất cũng không tự điền lại.
  late bool _cleared;

  // Giữ riêng: món có thể biến mất khỏi danh mục hoặc tủ trong lúc màn này còn mở.
  late final Food _food = _catalog.foodOf(widget.item.foodId);
  Catalog get _catalog => widget.store.fridge!.catalog;
  Unit get _unit => _catalog.unitOf(_unitId);

  @override
  void initState() {
    super.initState();
    _reset(widget.item);
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _reset(FridgeItem item) {
    _item = item;
    _typed = (quantity: item.quantity, unitId: item.unitId);
    _unitId = item.unitId;
    _place = item.place;
    _expiresOn = item.expiresOn;
    _estimated = item.estimated;
    _cleared = false;
    _amount.text = formatNumber(item.quantity);
  }

  // ---------- Số lượng ----------

  double? get _quantity {
    final n = parseNumber(_amount.text);
    return n == null || n < 0.001 ? null : n;
  }

  void _typeAmount(String _) => setState(() {
    if (_quantity case final q?) _typed = (quantity: q, unitId: _unitId);
    errors = const {};
  });

  void _setAmount(double q) {
    _amount.text = formatNumber(q);
    _typeAmount('');
  }

  Future<void> _chooseUnit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final id = await showAppSheet<int>(
      context,
      title: 'Đơn vị',
      child: Builder(
        builder: (context) => ChoiceGroup<int>(
          label: 'Cùng khối lượng hoặc thể tích thì số được đổi theo.',
          options: {for (final u in _catalog.units) if (!u.hidden || u.id == _item.unitId) u.id: u.name},
          selected: _unitId,
          onChanged: (id) => Navigator.of(context).pop(id),
        ),
      ),
    );
    if (id == null || !mounted) return;
    setState(() {
      _unitId = id;
      final q = convertAmount(_food, _typed.quantity, _catalog.unitOf(_typed.unitId), _unit);
      if (q != null && _quantity != null) _amount.text = formatNumber(q);
    });
  }

  // ---------- Nơi cất và hạn dùng ----------

  /// Để nguyên chỗ thì tính từ ngày đã cất, chuyển chỗ thì tính từ hôm nay (BR-09).
  DateTime? _estimateAt(Place p) => estimateExpiry(_catalog.shelfLifeOf(_food), p, p == _item.place ? _item.storedOn : widget.today);

  void _setPlace(Place p) => setState(() {
    _place = p;
    if (!_estimated && (_expiresOn != null || _cleared)) return; // hạn người dùng nhập luôn được giữ
    if (p == _item.place && (_item.estimated || _item.expiresOn == null)) {
      // Quay về chỗ cũ thì về đúng hạn cũ.
      _expiresOn = _item.expiresOn;
      _estimated = _item.estimated;
    } else {
      _expiresOn = _estimateAt(p);
      _estimated = _expiresOn != null;
    }
  });

  void _setExpiry(DateTime? day, {bool estimated = false}) => setState(() {
    _expiresOn = day;
    _estimated = estimated;
    _cleared = day == null;
  });

  Future<void> _pickDate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final now = widget.today;
    final from = addDays(now, -730), to = addDays(now, 3650), start = _expiresOn ?? now;
    final day = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: start.isBefore(from) ? start : from,
      lastDate: start.isAfter(to) ? start : to,
      currentDate: now,
      helpText: 'Chọn hạn dùng',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
    );
    if (day != null && mounted) _setExpiry(day);
  }

  void _addExpiry() {
    final day = _estimateAt(_place);
    day == null ? _pickDate() : _setExpiry(day, estimated: true);
  }

  String get _expiryHint {
    if (_expiresOn != null) return _estimated ? 'Ước tính theo loại và nơi cất' : 'Hạn đã nhập';
    if (!_catalog.shelfLifeOf(_food).needsExpiry) return 'Món này không cần theo dõi hạn';
    return _estimateAt(_place) == null ? 'Chưa có gợi ý hạn cho nơi cất này' : 'Không theo dõi hạn của món này';
  }

  // ---------- Lưu ----------

  void _close(String message, {int? undoId}) => Navigator.of(context).pop<ItemDone>((message: message, name: _food.name, undoId: undoId));

  /// Bị từ chối vì người khác vừa sửa hay vừa lấy ra: hiện đúng thứ đang có trong tủ.
  Future<void> _send(Map<String, String?> check, Future<void> Function() run) {
    FocusManager.instance.primaryFocus?.unfocus();
    return submit(check, () async {
      try {
        await run();
      } on ApiException catch (e) {
        if (!mounted) return;
        if (e.code == 'item_gone') return _close(e.message);
        if (e.code == 'changed') {
          if (widget.store.fridge?.itemOf(_item.id) case final now?) _reset(now);
        }
        rethrow;
      }
    });
  }

  Future<void> _save() => _send({'quantity': _quantity == null ? 'Số lượng phải lớn hơn 0' : null}, () async {
    await widget.store.update(_item, (quantity: _quantity!, unitId: _unitId, place: _place), expiresOn: _expiresOn, estimated: _estimated);
    if (mounted) _close('Đã lưu ${_food.name}');
  });

  Future<void> _takeOut() async {
    final reason = await showAppSheet<TakeOutReason>(context, title: 'Lấy ${_food.name} ra khỏi tủ', child: const _Reasons());
    if (reason == null || !mounted) return;
    await _send({}, () async {
      final undoId = await widget.store.takeOut(_item, reason);
      if (mounted) _close('${_food.name}: ${reason == TakeOutReason.used ? 'đã dùng' : 'bỏ đi'}', undoId: undoId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = _quantity;
    final amountError = errors['quantity'] ?? (_amount.text.isNotEmpty && q == null ? 'Số lượng phải lớn hơn 0' : null);
    final less = q == null ? null : _unit.down(q);
    return FormPage(
      title: _food.name,
      subtitle: _catalog.categoryOf(_food.categoryId).name,
      action: PrimaryButton('Lưu', busy: busy, onPressed: _save),
      children: [
        ...formErrorBox,
        Panel(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SettingLine(
                    label: 'Còn lại',
                    child: AmountField(
                      controller: _amount,
                      unit: _unit.name,
                      hasError: amountError != null,
                      onChanged: _typeAmount,
                      onUnit: _chooseUnit,
                      onMinus: less == null ? null : () => _setAmount(less),
                      onPlus: () => _setAmount(_unit.up(q ?? 0)),
                    ),
                  ),
                  if (amountError != null) FieldError(amountError),
                  const SizedBox(height: 12),
                  ChoiceGroup<Place>(label: 'Nơi cất', options: {for (final p in Place.values) p: p.label}, selected: _place, onChanged: _setPlace),
                  const SizedBox(height: 12),
                  SettingLine(label: 'Hạn dùng', child: _expiry()),
                  SettingLine(
                    label: _expiryHint,
                    labelStyle: AppText.small,
                    child: _expiresOn == null ? const SizedBox() : Transform.translate(offset: const Offset(8, 0), child: LinkButton('Không ghi hạn', onPressed: () => _setExpiry(null))),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SecondaryButton('Lấy ra khỏi tủ', icon: LucideIcons.package, onPressed: busy ? null : _takeOut),
      ],
    );
  }

  Widget _expiry() {
    final day = _expiresOn;
    if (day == null) return Transform.translate(offset: const Offset(8, 0), child: LinkButton('Thêm hạn', onPressed: _addExpiry));
    return QuantityStepper(
      value: '${weekdayShort(day)} ${dateNear(day, widget.today)}',
      minValueWidth: 84,
      onValue: _pickDate,
      valueLabel: 'Chọn ngày trên lịch',
      minusLabel: 'Sớm hơn một ngày',
      plusLabel: 'Muộn hơn một ngày',
      onMinus: () => _setExpiry(addDays(day, -1)),
      onPlus: () => _setExpiry(addDays(day, 1)),
    );
  }
}

class _Reasons extends StatelessWidget {
  const _Reasons();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Món này đã được dùng hay phải bỏ đi?', style: AppText.body),
      const SizedBox(height: 16),
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, (reason, icon, label)) in const [(TakeOutReason.used, LucideIcons.utensils, 'Đã dùng'), (TakeOutReason.discarded, LucideIcons.trash2, 'Bỏ đi')].indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(reason),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.surface,
                    foregroundColor: AppColors.ink,
                    side: const BorderSide(color: AppColors.controlBorder),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
                    textStyle: AppText.button,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 26), const SizedBox(height: 8), Text(label, textAlign: TextAlign.center)]),
                ),
              ),
            ],
          ],
        ),
      ),
    ],
  );
}
