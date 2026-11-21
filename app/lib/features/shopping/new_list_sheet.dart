import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/dates.dart';
import '../../data/home_store.dart';
import '../../data/request_id.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/tokens.dart';

/// [listId] null là người dùng muốn lấy từ kế hoạch bữa ăn.
typedef NewListResult = ({int? listId});

/// Tạo danh sách cho một ngày hoặc cả tuần.
class NewListSheet extends StatefulWidget {
  const NewListSheet({super.key, required this.store, required this.today});

  final HomeStore store;
  final DateTime today;

  @override
  State<NewListSheet> createState() => _NewListSheetState();
}

class _NewListSheetState extends State<NewListSheet> with FormSubmit {
  late final _name = TextEditingController(text: _nameFor(_day));
  late DateTime _day = widget.today;
  bool _week = false;

  final _request = RequestKey();

  static String _nameFor(DateTime day) => 'Đi chợ ${shortDate(day)}';

  DateTime get _from => _week ? widget.today : _day;
  DateTime get _to => _week ? addDays(widget.today, 6) : _day;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Tên chạy theo ngày cho tới khi người dùng tự đặt tên.
  void _change(void Function() change) => setState(() {
    final untouched = _name.text == _nameFor(_from);
    change();
    if (untouched) _name.text = _nameFor(_from);
  });

  Future<void> _save() => submit({'name': checkFilled(_name.text, 'Nhập tên danh sách')}, () async {
    final id = await widget.store.createList(_name.text, _from, _to, _request.of((_name.text, _from, _to)));
    close((listId: id));
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ...formErrorBox,
      ChoiceGroup<bool>(label: 'Mua cho', options: const {false: 'Một ngày', true: 'Cả tuần'}, selected: _week, onChanged: (v) => _change(() => _week = v)),
      const SizedBox(height: 12),
      if (_week)
        Text('Từ hôm nay ${shortDate(_from)} đến ${weekdayShort(_to)} ${shortDate(_to)}', style: AppText.body)
      else
        DayPicker(today: widget.today, selected: _day, onChanged: (d) => _change(() => _day = d)),
      const SizedBox(height: 16),
      LabeledField(
        label: 'Tên danh sách',
        controller: _name,
        error: errors['name'],
        textInputAction: TextInputAction.done,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => clearError('name'),
        onSubmitted: (_) => _save(),
      ),
      const SizedBox(height: 20),
      PrimaryButton('Chọn món', busy: busy, onPressed: _save),
      const SizedBox(height: 8),
      SecondaryButton('Lấy từ kế hoạch bữa ăn', icon: LucideIcons.calendarDays, onPressed: busy ? null : () => close((listId: null))),
    ],
  );
}
