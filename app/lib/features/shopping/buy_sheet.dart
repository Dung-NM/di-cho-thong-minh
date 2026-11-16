import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/home_store.dart';
import '../../data/shopping.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/inputs.dart';
import '../../ui/panels.dart';
import '../../ui/tokens.dart';
import '../food/amount_editor.dart';
import '../food/storage_editor.dart';

enum BuyChoice { save, unbuy, remove }

typedef BuyResult = ({BuyChoice choice, Purchase? purchase});

/// Ghi số thực mua, nơi cất, hạn và giá của một món (FR-05). Chỉ trả về lựa chọn; ghi được cả khi mất mạng.
class BuySheet extends StatefulWidget {
  const BuySheet({super.key, required this.store, required this.item, required this.today});

  final HomeStore store;
  final ShoppingItem item;
  final DateTime today;

  @override
  State<BuySheet> createState() => _BuySheetState();
}

class _BuySheetState extends State<BuySheet> {
  late final _catalog = widget.store.fridge!.catalog;
  late final _food = _catalog.foodOf(widget.item.foodId);
  late final Purchase _start = widget.item.bought ?? widget.store.usualPurchase(widget.item, widget.today);
  late final _amount = AmountEditor(_catalog, _food, _start.quantity, widget.item.unitId);
  late final _price = TextEditingController(text: MoneyField.textOf(_start.price));

  /// Null khi món đã được lấy hết khỏi tủ: chỉ còn sửa được số đã mua và giá.
  late final StorageEditor? _storage = _start.place == null
      ? null
      : StorageEditor(_catalog.shelfLifeOf(_food), today: widget.today, place: _start.place!, expiresOn: _start.expiresOn, estimated: _start.estimated);
  String? _error;

  bool get _bought => widget.item.bought != null;

  @override
  void dispose() {
    _amount.dispose();
    _price.dispose();
    super.dispose();
  }

  void _close(BuyChoice choice, [Purchase? purchase]) => Navigator.of(context).pop<BuyResult>((choice: choice, purchase: purchase));

  void _save() {
    if (_amount.error != null) return setState(() => _error = _amount.error);
    _close(BuyChoice.save, Purchase(quantity: _amount.quantity!, place: _storage?.place, expiresOn: _storage?.expiresOn, estimated: _storage?.estimated ?? false, price: MoneyField.amountOf(_price.text)));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Cần mua ${formatNumber(widget.item.quantity)} ${_amount.unit.name}', style: AppText.small),
      const SizedBox(height: 12),
      AmountLine(_amount, label: 'Thực mua', error: _error, onChanged: () => setState(() => _error = null)),
      const SizedBox(height: 12),
      if (_storage case final storage?)
        StorageFields(storage, onChanged: () => setState(() {}))
      else
        const NoteBox(icon: LucideIcons.info, tone: NoteTone.info, text: 'Món này đã được lấy hết khỏi tủ. Sửa ở đây không làm tủ thay đổi.'),
      const SizedBox(height: 12),
      SettingLine(label: 'Giá (không bắt buộc)', child: MoneyField(controller: _price, label: 'Giá')),
      const SizedBox(height: 20),
      PrimaryButton(_bought ? 'Lưu' : 'Đã mua, cất vào tủ', onPressed: _save),
      const SizedBox(height: 8),
      _bought
          ? SecondaryButton('Bỏ đánh dấu', icon: LucideIcons.undo2, onPressed: () => _close(BuyChoice.unbuy))
          : SecondaryButton('Bỏ khỏi danh sách', icon: LucideIcons.trash2, color: AppColors.danger, onPressed: () => _close(BuyChoice.remove)),
    ],
  );
}
