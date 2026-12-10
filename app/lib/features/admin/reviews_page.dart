import 'package:flutter/services.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/admin.dart';
import '../../data/api_client.dart';
import '../../data/home_store.dart';
import '../../data/models.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/form.dart';
import '../../ui/headers.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import 'admin_load.dart';

/// Quản trị viên xem lại thực phẩm riêng và công thức các nhà tự nhập.
class ReviewsPage extends StatefulWidget {
  const ReviewsPage({super.key, required this.api, required this.store});

  final ApiClient api;
  final HomeStore store;

  @override
  State<ReviewsPage> createState() => _ReviewsPageState();
}

typedef _Reviews = ({Map<String, int> counts, List<ReviewItem> items, ReviewState at});

class _ReviewsPageState extends State<ReviewsPage> with AdminLoad<_Reviews, ReviewsPage> {
  ReviewState _state = ReviewState.waiting;

  @override
  Future<_Reviews> fetch() async {
    final at = _state, j = (await widget.api.get('/admin/reviews', query: {'state': at.code}))! as Json;
    return (counts: (j['counts'] as Json).cast<String, int>(), items: [for (final i in (j['items'] as List).cast<Json>()) ReviewItem.fromJson(i)], at: at);
  }

  Future<void> _open(ReviewItem item) async {
    final done = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => _ReviewPage(api: widget.api, store: widget.store, item: item)));
    if (done == null || !mounted) return;
    toast(done);
    await load();
    widget.store.refreshQuietly().ignore(); // có thể là món của chính nhà mình
  }

  static String _nothing(ReviewState s) => switch (s) {
    ReviewState.waiting => 'Không còn gì chờ duyệt.',
    ReviewState.ok => 'Chưa duyệt mục nào.',
    ReviewState.hidden => 'Không ẩn mục nào.',
  };

  @override
  Widget build(BuildContext context) => ActionPage(
    messenger: messenger,
    header: const PageHeader('Duyệt nội dung', subtitle: 'Quản trị viên'),
    action: retryButton,
    body: loaded(
      (d) => [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in ReviewState.values)
              ChoicePill(
                '${s.label} (${d.counts[s.code]})',
                selected: s == _state,
                onTap: () {
                  setState(() => _state = s);
                  load();
                },
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text('Thực phẩm và công thức người dùng tự nhập, mới nhất trước. App không cho biết nhà nào đã nhập.', style: AppText.small),
        const SizedBox(height: 16),
        if (d.items.isEmpty) NothingHere(_nothing(d.at)) else Panel(children: [for (final i in d.items) _row(i)]),
        if (d.items.length < d.counts[d.at.code]!) ...[const SizedBox(height: 12), Text('Đang hiện ${d.items.length} mục mới nhất.', style: AppText.small)],
      ],
    ),
  );

  Widget _row(ReviewItem i) => ListRow(
    leading: Icon(i.isRecipe ? LucideIcons.bookOpen : LucideIcons.carrot, size: 22, color: AppColors.ink),
    title: i.name,
    detail: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(i.about, style: AppText.small),
        if (i.doubts.isNotEmpty) Text(i.doubts.length == 1 ? i.doubts.first : '${i.doubts.length} chỗ cần xem lại', style: AppText.small.copyWith(color: AppColors.warning, fontWeight: FontWeight.w600)),
      ],
    ),
    showChevron: true,
    onTap: () => _open(i),
  );
}

/// Xem một mục rồi duyệt hoặc ẩn. Thực phẩm thì sửa được tên và loại. Trả về câu báo khi xong.
class _ReviewPage extends StatefulWidget {
  const _ReviewPage({required this.api, required this.store, required this.item});

  final ApiClient api;
  final HomeStore store;
  final ReviewItem item;

  @override
  State<_ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<_ReviewPage> with FormSubmit {
  ReviewItem get _item => widget.item;
  late final _name = TextEditingController(text: _item.name);
  late int? _categoryId = _item.categoryId;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _send(ReviewState state, String done, {String? note}) {
    FocusManager.instance.primaryFocus?.unfocus();
    return submit({'name': _item.isRecipe ? null : checkFilled(_name.text, 'Nhập tên thực phẩm')}, () async {
      try {
        await widget.api.put('/admin/reviews/${_item.type}/${_item.id}', {
          'state': state.code,
          if (_item.isRecipe) ...{'version': _item.version, 'note': note} else ...{'name': _name.text, 'categoryId': _categoryId},
        });
        close(done);
      } on ApiException catch (e) {
        // Người nhập vừa sửa hoặc xóa: quay về danh sách để xem bản mới.
        if (e.code != 'changed' && e.code != 'not_found') rethrow;
        close(e.message);
      }
    });
  }

  Future<void> _hide() async {
    if (!_item.isRecipe) return _send(ReviewState.hidden, 'Đã ẩn ${_item.name}');
    final note = await showAppSheet<String>(context, title: 'Ẩn công thức này?', child: const _ReasonForm());
    if (note != null && mounted) await _send(ReviewState.hidden, 'Đã ẩn ${_item.name}', note: note);
  }

  Widget get _action {
    final hide = SecondaryButton('Ẩn', icon: LucideIcons.eyeOff, color: AppColors.danger, onPressed: busy ? null : _hide);
    PrimaryButton ok(String label, String done) => PrimaryButton(label, busy: busy, onPressed: () => _send(ReviewState.ok, done));
    return switch (_item.state) {
      ReviewState.waiting => ButtonPair(primaryFlex: 1.6, secondary: hide, primary: ok('Duyệt', 'Đã duyệt ${_item.name}')),
      ReviewState.ok when _item.isRecipe => hide,
      ReviewState.ok => ButtonPair(primaryFlex: 1.6, secondary: hide, primary: ok('Lưu', 'Đã lưu ${_name.text.trim()}')),
      ReviewState.hidden => ok('Cho dùng lại', 'Đã cho dùng lại ${_item.name}'),
    };
  }

  @override
  Widget build(BuildContext context) => FormPage(
    title: _item.name,
    subtitle: '${_item.isRecipe ? 'Công thức' : 'Thực phẩm'} · nhập ngày ${fullDate(_item.createdAt)}',
    action: _action,
    children: [
      ...formErrorBox,
      if (_item.note case final note?) ...[NoteBox(icon: LucideIcons.eyeOff, tone: NoteTone.info, text: 'Đang ẩn vì: $note'), const SizedBox(height: 16)],
      if (_item.doubts.isNotEmpty) ...[NoteBox(icon: LucideIcons.triangleAlert, text: _item.doubts.join('\n')), const SizedBox(height: 16)],
      ..._item.isRecipe ? _recipe : _food,
    ],
  );

  List<Widget> get _food => [
    LabeledField(
      label: 'Tên thực phẩm',
      controller: _name,
      error: errors['name'],
      textInputAction: TextInputAction.done,
      textCapitalization: TextCapitalization.sentences,
      onChanged: (_) => clearError('name'),
    ),
    const SizedBox(height: 18),
    ChoiceGroup<int>(
      label: 'Loại',
      options: {for (final c in widget.store.fridge!.catalog.categories) if (!c.hidden || c.id == _item.categoryId) c.id: c.name},
      selected: _categoryId,
      onChanged: (id) => setState(() => _categoryId = id),
    ),
    const SizedBox(height: 18),
    Text('Đơn vị hay dùng: ${_item.unit}', style: AppText.body),
    const SizedBox(height: 8),
    Text('Ẩn thì nhà đó không chọn thêm món này được, còn món đang có trong tủ và danh sách vẫn giữ nguyên.', style: AppText.small),
  ];

  List<Widget> get _recipe => [
    Semantics(header: true, child: Text('Nguyên liệu cho ${_item.servings} người', style: AppText.section)),
    const SizedBox(height: 8),
    Panel(children: [for (final i in _item.ingredients) ListRow(title: i.name, trailing: Text('${formatNumber(i.quantity)} ${i.unit}', style: AppText.body))]),
    const SizedBox(height: 20),
    Semantics(header: true, child: Text('Cách nấu', style: AppText.section)),
    const SizedBox(height: 8),
    if (_item.steps.isEmpty)
      Text('Người nhập chưa ghi cách nấu.', style: AppText.body.copyWith(color: AppColors.muted))
    else
      for (final (n, s) in _item.steps.indexed) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('${n + 1}. $s', style: AppText.body)),
  ];
}

class _ReasonForm extends StatefulWidget {
  const _ReasonForm();

  @override
  State<_ReasonForm> createState() => _ReasonFormState();
}

class _ReasonFormState extends State<_ReasonForm> with FormSubmit {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _done() => submit({'note': checkFilled(_note.text, 'Ghi lý do để người nhập biết mà sửa')}, () async => close(_note.text.trim()));

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Nhà đã nhập vẫn thấy công thức kèm lý do này. Họ sửa lại rồi lưu thì dùng tiếp được, và công thức quay về mục Chờ duyệt.', style: AppText.small),
      const SizedBox(height: 16),
      LabeledField(label: 'Lý do', hint: 'Ví dụ: lượng muối quá nhiều', controller: _note, error: errors['note'], minLines: 2, inputFormatters: [LengthLimitingTextInputFormatter(200)], textCapitalization: TextCapitalization.sentences, onChanged: (_) => clearError('note')),
      const SizedBox(height: 16),
      PrimaryButton('Ẩn công thức', onPressed: _done),
    ],
  );
}
