import 'package:material_ui/material_ui.dart';

import '../../data/dates.dart';
import '../../data/home_store.dart';
import '../../data/request_id.dart';
import '../../ui/buttons.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/tokens.dart';

/// Tạo danh sách cho một ngày hoặc cả tuần. Trả về mã danh sách mới.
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

  /// Gửi lại cùng nội dung thì cùng một mã, để không thành hai danh sách.
  ({String id, Object what})? _request;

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
    final what = (_name.text, _from, _to);
    if (_request?.what != what) _request = (id: newRequestId(), what: what);
    final id = await widget.store.createList(_name.text, _from, _to, _request!.id);
    if (mounted) Navigator.of(context).pop(id);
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
    ],
  );
}
