import 'package:material_ui/material_ui.dart';

import '../../data/fridge.dart';
import '../../data/home_store.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/panels.dart';
import '../../ui/tokens.dart';
import '../food/food_tile.dart';
import '../outcome.dart';

/// Mở tủ ra đối chiếu một lượt: món nào đã hết, món nào bỏ đi thì chạm (FR-24). Trả về [Outcome].
class QuickCheckPage extends StatefulWidget {
  const QuickCheckPage({super.key, required this.store, required this.today});

  final HomeStore store;
  final DateTime today;

  @override
  State<QuickCheckPage> createState() => _QuickCheckPageState();
}

class _QuickCheckPageState extends State<QuickCheckPage> with FormSubmit {
  final _scroll = ScrollController();
  final _gone = <int, TakeOutReason>{};

  /// Mã hoàn tác của những món đã lấy ra.
  final _undo = <int>[];

  HomeStore get _store => widget.store;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Món để lâu nhất đứng trước: dễ là món đã hết mà quên ghi.
  List<FridgeItem> get _items => [..._store.fridge!.items]..sort((a, b) => a.storedOn != b.storedOn ? a.storedOn.compareTo(b.storedOn) : a.id - b.id);

  Future<void> _save() async {
    await submit({}, () async {
      for (final i in _items) {
        if (_gone[i.id] case final reason?) {
          _undo.add(await _store.takeOut(i, reason));
          _gone.remove(i.id);
        }
      }
      close(
        Outcome(
          'Đã lấy ${_undo.length} món ra khỏi tủ',
          undo: () async {
            while (_undo.isNotEmpty) {
              await _store.undo(_undo.last);
              _undo.removeLast();
            }
          },
          undone: 'Đã đưa các món trở lại tủ',
        ),
      );
    });
    if (mounted && formError != null && _scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _store,
    builder: (context, _) {
      final items = _items, count = items.where((i) => _gone.containsKey(i.id)).length;
      return FormPage(
        title: 'Kiểm tra tủ',
        controller: _scroll,
        action: PrimaryButton(count == 0 ? 'Tủ vẫn đúng' : 'Lấy $count món ra', busy: busy, onPressed: count == 0 ? () => Navigator.of(context).pop(_undo.isEmpty ? const Outcome('Tủ vẫn đúng') : null) : _save),
        children: [
          ...formErrorBox,
          Text('Mở tủ ra xem, món nào không còn thì chạm vào.', style: AppText.body.copyWith(color: AppColors.muted)),
          const SizedBox(height: 14),
          Panel(children: [for (final i in items) _row(i)]),
        ],
      );
    },
  );

  Widget _row(FridgeItem i) {
    final fridge = _store.fridge!, food = fridge.catalog.foodOf(i.foodId), gone = _gone[i.id];
    return ListRow(
      leading: CatalogTile(fridge.catalog, food),
      title: food.name,
      subtitle: [i.place.label, if (i.expiresOn case final day?) expiryText(day, widget.today)].join(' · '),
      struck: gone != null,
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 110),
        child: Text('${formatNumber(i.quantity)} ${fridge.unitOf(i).name}', textAlign: TextAlign.end, style: AppText.rowTitle),
      ),
      below: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (reason, label) in const [(null, 'Còn'), (TakeOutReason.used, 'Đã hết'), (TakeOutReason.discarded, 'Bỏ đi')])
            ChoicePill(label, selected: gone == reason, onTap: () => busy ? null : setState(() => reason == null ? _gone.remove(i.id) : _gone[i.id] = reason)),
        ],
      ),
    );
  }
}
