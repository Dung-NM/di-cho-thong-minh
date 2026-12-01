import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/catalog.dart';
import '../../data/fridge.dart';
import '../../data/text.dart';
import '../../ui/tokens.dart';
import '../food/amount_editor.dart';

/// Lấy ra bao nhiêu và vì sao; [quantity] null là lấy hết.
typedef TakeOut = ({TakeOutReason reason, double? quantity});

/// Bảng lấy một món ra khỏi tủ, điền sẵn là lấy hết.
class TakeOutSheet extends StatefulWidget {
  const TakeOutSheet({super.key, required this.catalog, required this.item});

  final Catalog catalog;
  final FridgeItem item;

  @override
  State<TakeOutSheet> createState() => _TakeOutSheetState();
}

class _TakeOutSheetState extends State<TakeOutSheet> {
  late final _amount = AmountEditor(widget.catalog, widget.catalog.foodOf(widget.item.foodId), widget.item.quantity, widget.item.unitId);
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _done(TakeOutReason reason) {
    final q = _amount.quantity, has = widget.item.quantity;
    if (q == null || q > has) return setState(() => _error = _amount.error ?? 'Tủ chỉ còn ${formatNumber(has)} ${_amount.unit.name}');
    Navigator.of(context).pop<TakeOut>((reason: reason, quantity: q == has ? null : q));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AmountLine(_amount, label: 'Lấy ra', error: _error, onChanged: () => setState(() => _error = null)),
      const SizedBox(height: 16),
      TakeOutChoices(used: 'Đã dùng', onChosen: _done),
    ],
  );
}

/// Hai nút to: đã dùng, hoặc bỏ đi.
class TakeOutChoices extends StatelessWidget {
  const TakeOutChoices({super.key, required this.used, required this.onChosen});

  final String used;
  final ValueChanged<TakeOutReason> onChosen;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (reason, icon, label)) in [(TakeOutReason.used, LucideIcons.utensils, used), (TakeOutReason.discarded, LucideIcons.trash2, 'Bỏ đi')].indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              onPressed: () => onChosen(reason),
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
  );
}
