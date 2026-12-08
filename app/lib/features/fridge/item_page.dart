import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/catalog.dart';
import '../../data/fridge.dart';
import '../../data/home_store.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../food/amount_editor.dart';
import '../food/storage_editor.dart';
import '../outcome.dart';
import 'take_out_sheet.dart';

/// Sửa một món trong tủ hoặc lấy nó ra (FR-07). Trả về [Outcome].
class ItemPage extends StatefulWidget {
  const ItemPage({super.key, required this.store, required this.item, required this.today});

  final HomeStore store;
  final FridgeItem item;
  final DateTime today;

  @override
  State<ItemPage> createState() => _ItemPageState();
}

class _ItemPageState extends State<ItemPage> with FormSubmit {
  late FridgeItem _item;

  // Giữ riêng: món có thể biến mất khỏi danh mục hoặc tủ trong lúc màn này còn mở.
  late final Catalog _catalog = widget.store.fridge!.catalog;
  late final Food _food = _catalog.foodOf(widget.item.foodId);
  late final _amount = AmountEditor(_catalog, _food, widget.item.quantity, widget.item.unitId);
  late StorageEditor _storage;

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
    _amount.reset(item.quantity, item.unitId);
    _storage = StorageEditor(_catalog.shelfLifeOf(_food), today: widget.today, place: item.place, expiresOn: item.expiresOn, estimated: item.estimated, storedOn: item.storedOn);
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
          selected: _amount.unitId,
          onChanged: (id) => Navigator.of(context).pop(id),
        ),
      ),
    );
    if (id != null && mounted) setState(() => _amount.setUnit(id));
  }

  // ---------- Lưu ----------

  void _close(String message, {int? undoId}) =>
      Navigator.of(context).pop(Outcome(message, undo: undoId == null ? null : () => widget.store.undo(undoId), undone: 'Đã đưa ${_food.name} trở lại tủ'));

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

  Future<void> _save() => _send({'quantity': _amount.error}, () async {
    await widget.store.update(_item, (quantity: _amount.quantity!, unitId: _amount.unitId, place: _storage.place), expiresOn: _storage.expiresOn, estimated: _storage.estimated);
    if (mounted) _close('Đã lưu ${_food.name}');
  });

  Future<void> _takeOut() async {
    final out = await showAppSheet<TakeOut>(context, title: 'Lấy ${_food.name} ra khỏi tủ', child: TakeOutSheet(catalog: _catalog, item: _item));
    if (out == null || !mounted) return;
    await _send({}, () async {
      final undoId = await widget.store.takeOut(_item, out.reason, quantity: out.quantity);
      final some = out.quantity == null ? '' : ' ${formatNumber(out.quantity!)} ${_catalog.unitOf(_item.unitId).name}';
      if (mounted) _close('${_food.name}: ${out.reason == TakeOutReason.used ? 'đã dùng' : 'bỏ đi'}$some', undoId: undoId);
    });
  }

  @override
  Widget build(BuildContext context) => FormPage(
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
                  AmountLine(_amount, label: 'Còn lại', error: errors['quantity'], onUnit: _chooseUnit, onChanged: () => setState(() => errors = const {})),
                  const SizedBox(height: 12),
                  StorageFields(_storage, onChanged: () => setState(() {})),
                ],
              ),
            ),
          ],
        ),
        if (_catalog.storageAdvice(_food) case final advice?) ...[
          const SizedBox(height: 12),
          NoteBox(icon: LucideIcons.lightbulb, tone: NoteTone.info, text: advice),
        ],
        const SizedBox(height: 16),
        SecondaryButton('Lấy ra khỏi tủ', icon: LucideIcons.package, onPressed: busy ? null : _takeOut),
      ],
    );
}
