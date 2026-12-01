import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/catalog.dart';
import '../../data/fridge.dart';
import '../../data/home_store.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../food/storage_editor.dart';
import '../outcome.dart';
import 'take_out_sheet.dart';

/// Xem và sửa một món đã nấu còn thừa, hoặc ăn, bỏ đi mấy phần (FR-25). Trả về [Outcome].
class LeftoverPage extends StatefulWidget {
  const LeftoverPage({super.key, required this.store, required this.item, required this.today});

  final HomeStore store;
  final Leftover item;
  final DateTime today;

  @override
  State<LeftoverPage> createState() => _LeftoverPageState();
}

class _LeftoverPageState extends State<LeftoverPage> with FormSubmit {
  late Leftover _item;
  late int _servings;
  late StorageEditor _storage;

  HomeStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    _reset(widget.item);
  }

  void _reset(Leftover l) {
    _item = l;
    _servings = l.servings;
    _storage = StorageEditor(kLeftoverLife, today: widget.today, place: l.place, expiresOn: l.expiresOn, estimated: l.estimated, storedOn: l.storedOn);
  }

  Future<void> _send(Future<void> Function() run) => submit({}, () async {
    try {
      await run();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'item_gone') return close(Outcome(e.message));
      if (e.code == 'changed') {
        if (_store.fridge!.leftovers.where((l) => l.id == _item.id).firstOrNull case final now?) _reset(now);
      }
      rethrow;
    }
  });

  Future<void> _save() => _send(() async {
    await _store.updateLeftover(_item, (servings: _servings, place: _storage.place, expiresOn: _storage.expiresOn!, estimated: _storage.estimated));
    close(Outcome('Đã lưu ${_item.name}'));
  });

  Future<void> _takeOut() async {
    final done = await showAppSheet<({TakeOutReason reason, int servings})>(context, title: 'Lấy ${_item.name} ra khỏi tủ', child: _ServingsSheet(_item.servings));
    if (done == null || !mounted) return;
    await _send(() async {
      final undoId = await _store.takeLeftover(_item, done.reason, done.servings);
      close(Outcome('${_item.name}: ${done.reason == TakeOutReason.used ? 'đã ăn' : 'bỏ đi'} ${done.servings} phần', undo: () => _store.undoLeftover(undoId), undone: 'Đã đưa ${_item.name} trở lại tủ'));
    });
  }

  @override
  Widget build(BuildContext context) => FormPage(
    title: _item.name,
    subtitle: 'Món đã nấu',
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
                PortionLine(label: 'Còn lại', value: _servings, max: 100, onChanged: (n) => setState(() => _servings = n)),
                const SizedBox(height: 12),
                StorageFields(_storage, places: const [Place.cool, Place.freezer], mustExpire: true, onChanged: () => setState(() {})),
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

/// Chọn số phần, có nút bớt và thêm.
class PortionLine extends StatelessWidget {
  const PortionLine({super.key, required this.label, required this.value, required this.max, required this.onChanged});

  final String label;
  final int value, max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => SettingLine(
    label: label,
    child: QuantityStepper(
      value: '$value phần',
      minusLabel: 'Bớt một phần',
      plusLabel: 'Thêm một phần',
      onMinus: value > 1 ? () => onChanged(value - 1) : null,
      onPlus: value < max ? () => onChanged(value + 1) : null,
    ),
  );
}

class _ServingsSheet extends StatefulWidget {
  const _ServingsSheet(this.max);

  final int max;

  @override
  State<_ServingsSheet> createState() => _ServingsSheetState();
}

class _ServingsSheetState extends State<_ServingsSheet> {
  late int _servings = widget.max;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.max > 1) ...[PortionLine(label: 'Lấy ra', value: _servings, max: widget.max, onChanged: (n) => setState(() => _servings = n)), const SizedBox(height: 16)],
      TakeOutChoices(used: 'Đã ăn', onChosen: (reason) => Navigator.of(context).pop((reason: reason, servings: _servings))),
    ],
  );
}
