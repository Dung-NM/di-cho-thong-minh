import 'package:material_ui/material_ui.dart';

import '../../data/catalog.dart';
import '../../data/dates.dart';
import '../../data/fridge.dart';
import '../../ui/buttons.dart';
import '../../ui/inputs.dart';
import '../../ui/tokens.dart';

/// Nơi cất và hạn dùng đang chọn của một món. Hạn gợi ý chạy theo nơi cất, hạn người dùng nhập thì được giữ (BR-09).
class StorageEditor {
  StorageEditor(this.life, {required this.today, required this.place, required this.expiresOn, required this.estimated, DateTime? storedOn})
    : _start = (place: place, expiresOn: expiresOn, estimated: estimated, storedOn: storedOn ?? today);

  final ShelfLife life;
  final DateTime today;
  final ({Place place, DateTime? expiresOn, bool estimated, DateTime storedOn}) _start;

  Place place;
  DateTime? expiresOn;
  bool estimated;

  /// Người dùng vừa bấm Không ghi hạn, nên đổi nơi cất cũng không tự điền lại.
  bool _cleared = false;

  /// Để nguyên chỗ thì tính từ ngày đã cất, chuyển chỗ thì tính từ hôm nay.
  DateTime? _estimateAt(Place p) => estimateExpiry(life, p, p == _start.place ? _start.storedOn : today);

  void setPlace(Place p) {
    place = p;
    if (!estimated && (expiresOn != null || _cleared)) return;
    if (p == _start.place && (_start.estimated || _start.expiresOn == null)) {
      // Quay về chỗ cũ thì về đúng hạn cũ.
      expiresOn = _start.expiresOn;
      estimated = _start.estimated;
    } else {
      expiresOn = _estimateAt(p);
      estimated = expiresOn != null;
    }
  }

  void setExpiry(DateTime? day, {bool estimated = false}) {
    expiresOn = day;
    this.estimated = estimated;
    _cleared = day == null;
  }

  String get hint {
    if (expiresOn != null) return estimated ? 'Ước tính theo loại và nơi cất' : 'Hạn đã nhập';
    if (!life.needsExpiry) return 'Món này không cần theo dõi hạn';
    return _estimateAt(place) == null ? 'Chưa có gợi ý hạn cho nơi cất này' : 'Không theo dõi hạn của món này';
  }
}

/// Các ô chọn nơi cất và hạn dùng.
class StorageFields extends StatelessWidget {
  const StorageFields(this.editor, {super.key, required this.onChanged, this.places = Place.values, this.mustExpire = false});

  final StorageEditor editor;

  /// Gọi sau mỗi thay đổi, để vẽ lại.
  final VoidCallback onChanged;
  final List<Place> places;

  /// Luôn phải có hạn, ví dụ món đã nấu.
  final bool mustExpire;

  void _set(DateTime? day, {bool estimated = false}) {
    editor.setExpiry(day, estimated: estimated);
    onChanged();
  }

  Future<void> _pickDate(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final now = editor.today;
    final from = addDays(now, -730), to = addDays(now, 3650), start = editor.expiresOn ?? now;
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
    if (day != null && context.mounted) _set(day);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ChoiceGroup<Place>(
        label: 'Nơi cất',
        options: {for (final p in places) p: p.label},
        selected: editor.place,
        onChanged: (p) {
          editor.setPlace(p);
          onChanged();
        },
      ),
      const SizedBox(height: 12),
      SettingLine(label: 'Hạn dùng', child: _expiry(context)),
      if (mustExpire) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(editor.hint, style: AppText.small)) else SettingLine(
        label: editor.hint,
        labelStyle: AppText.small,
        child: editor.expiresOn == null ? const SizedBox() : Transform.translate(offset: const Offset(8, 0), child: LinkButton('Không ghi hạn', onPressed: () => _set(null))),
      ),
    ],
  );

  Widget _expiry(BuildContext context) {
    final day = editor.expiresOn;
    if (day == null) {
      final guess = editor._estimateAt(editor.place);
      return Transform.translate(offset: const Offset(8, 0), child: LinkButton('Thêm hạn', onPressed: () => guess == null ? _pickDate(context) : _set(guess, estimated: true)));
    }
    return QuantityStepper(
      value: '${weekdayShort(day)} ${dateNear(day, editor.today)}',
      minValueWidth: 84,
      onValue: () => _pickDate(context),
      valueLabel: 'Chọn ngày trên lịch',
      minusLabel: 'Sớm hơn một ngày',
      plusLabel: 'Muộn hơn một ngày',
      onMinus: () => _set(addDays(day, -1)),
      onPlus: () => _set(addDays(day, 1)),
    );
  }
}
