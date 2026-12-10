import 'dart:async';

import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/admin.dart';
import '../../data/models.dart';
import '../../data/session.dart';
import '../../ui/avatar.dart';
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

/// Quản trị viên tìm, tạo, sửa, khóa và xóa tài khoản (FR-17).
class AccountsPage extends StatefulWidget {
  const AccountsPage({super.key, required this.session});

  final Session session;

  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> with AdminLoad<({int total, List<Account> users}), AccountsPage> {
  final _query = TextEditingController();
  AccountFilter _filter = AccountFilter.all;
  Timer? _typing;

  @override
  void dispose() {
    _typing?.cancel();
    _query.dispose();
    super.dispose();
  }

  @override
  Future<({int total, List<Account> users})> fetch() async {
    final j = (await widget.session.api.get('/admin/users', query: {'q': _query.text.trim(), if (_filter != AccountFilter.all) 'state': _filter.name}))! as Json;
    return (total: j['total'] as int, users: [for (final u in (j['users'] as List).cast<Json>()) Account.fromJson(u)]);
  }

  void _onType(String _) {
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 300), load);
  }

  Future<void> _open([Account? account]) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final done = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => AccountForm(session: widget.session, account: account)));
    if (done == null || !mounted) return;
    toast(done);
    await load();
    // Có thể vừa sửa chính mình hoặc người trong nhà mình.
    widget.session.refreshQuietly().ignore();
  }

  @override
  Widget build(BuildContext context) => ActionPage(
    messenger: messenger,
    header: const PageHeader('Tài khoản', subtitle: 'Quản trị viên'),
    action: data == null ? retryButton : PrimaryButton('Tạo tài khoản', icon: LucideIcons.plus, onPressed: _open),
    body: loaded(
      (d) => [
        SearchField(hint: 'Tìm tên hoặc email', controller: _query, onChanged: _onType),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in AccountFilter.values)
              ChoicePill(
                f.label,
                selected: f == _filter,
                onTap: () {
                  setState(() => _filter = f);
                  load();
                },
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (d.users.isEmpty)
          const NothingHere('Không có tài khoản nào khớp.')
        else ...[
          Panel(children: [for (final u in d.users) _row(u)]),
          const SizedBox(height: 12),
          Text(d.total > d.users.length ? 'Đang hiện ${d.users.length} trong ${d.total} tài khoản, mới nhất trước. Tìm theo tên hoặc email để thấy người khác.' : '${d.total} tài khoản', style: AppText.small),
        ],
      ],
    ),
  );

  Widget _row(Account u) => ListRow(
    leading: Avatar(u.name, AppColors.avatars[u.id % AppColors.avatars.length]),
    title: u.name,
    detail: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(u.email, style: AppText.small),
        Text(u.home, style: AppText.small),
        if (u.isAdmin || u.locked || !u.verified)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [if (u.isAdmin) const Tag('Quản trị', active: true), if (u.locked) const Tag('Đang khóa'), if (!u.verified) const Tag('Chưa xác minh')],
            ),
          ),
      ],
    ),
    showChevron: true,
    onTap: () => _open(u),
  );
}

/// Tạo hoặc sửa một tài khoản. Trả về câu báo khi xong việc.
class AccountForm extends StatefulWidget {
  const AccountForm({super.key, required this.session, this.account});

  final Session session;

  /// Null là tạo mới.
  final Account? account;

  @override
  State<AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<AccountForm> with FormSubmit {
  late final _name = TextEditingController(text: widget.account?.name);
  late final _email = TextEditingController(text: widget.account?.email);

  String get _path => '/admin/users/${widget.account!.id}';
  bool get _isMe => widget.account?.id == widget.session.me.id;
  bool get _isOtherAdmin => !_isMe && (widget.account?.isAdmin ?? false);

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _do(Future<Object?> Function() send, String done, {Map<String, String?> check = const {}}) {
    FocusManager.instance.primaryFocus?.unfocus();
    return submit(check, () async {
      await send();
      close(done);
    });
  }

  Future<void> _save() {
    final body = {'name': _name.text, 'email': _email.text}, a = widget.account, name = _name.text.trim();
    return _do(
      () => a == null ? widget.session.api.post('/admin/users', body) : widget.session.api.put(_path, body),
      a == null ? 'Đã tạo tài khoản cho $name' : 'Đã lưu $name',
      check: {'name': checkFilled(_name.text, 'Nhập tên'), 'email': checkEmail(_email.text)},
    );
  }

  Future<void> _lock(Account a) async {
    final yes =
        a.locked ||
        await confirmSheet(
          context,
          title: 'Khóa tài khoản ${a.name}?',
          message: '${a.name} bị đăng xuất ngay và không đăng nhập được cho tới khi bạn mở khóa. Dữ liệu vẫn giữ nguyên.',
          confirm: 'Khóa tài khoản',
          cancel: 'Để sau',
          danger: true,
        );
    if (yes && mounted) await _do(() => widget.session.api.put('$_path/locked', {'locked': !a.locked}), a.locked ? 'Đã mở khóa ${a.name}' : 'Đã khóa ${a.name}');
  }

  Future<void> _remove(Account a) async {
    final home = !a.isOwner
        ? ''
        : a.householdSize > 1
        ? ' Người vào ${a.household} sớm nhất sẽ thành chủ hộ.'
        : ' ${a.household} chỉ có một người nên tủ lạnh, danh sách và công thức của nhà cũng bị xóa.';
    final yes = await confirmSheet(context, title: 'Xóa tài khoản ${a.name}?', message: 'Xóa rồi thì không lấy lại được.$home', confirm: 'Xóa hẳn', cancel: 'Giữ lại', danger: true);
    if (yes && mounted) await _do(() => widget.session.api.delete(_path), 'Đã xóa ${a.name}');
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.account;
    return FormPage(
      title: a == null ? 'Tạo tài khoản' : a.name,
      subtitle: a == null ? null : (_isMe ? 'Tài khoản của bạn' : 'Tạo ngày ${fullDate(a.createdAt)}'),
      action: _isOtherAdmin ? PrimaryButton('Đóng', onPressed: close) : PrimaryButton(a == null ? 'Tạo tài khoản' : 'Lưu', busy: busy, onPressed: _save),
      children: [
        ...formErrorBox,
        if (_isOtherAdmin) ...[
          const NoteBox(icon: LucideIcons.shieldCheck, tone: NoteTone.info, text: 'Đây là quản trị viên khác nên không sửa được ở đây. Muốn sửa thì bỏ quyền quản trị trên máy chủ trước.'),
          const SizedBox(height: 16),
          Text(a!.email, style: AppText.body),
        ] else ...[
          LabeledField(
            label: 'Tên',
            controller: _name,
            error: errors['name'],
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => clearError('name'),
          ),
          const SizedBox(height: 16),
          if (_isMe)
            Text('${a!.email}\nEmail của chính bạn không đổi được ở đây.', style: AppText.small)
          else
            LabeledField(
              label: 'Email',
              controller: _email,
              helper: a == null ? null : 'Đổi email thì người này phải xác minh lại và đăng nhập lại.',
              error: errors['email'],
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              onChanged: (_) => clearError('email'),
            ),
          if (a == null) ...[
            const SizedBox(height: 16),
            const NoteBox(
              icon: LucideIcons.info,
              tone: NoteTone.info,
              text: 'Người này nhận một mã qua email, rồi bấm Quên mật khẩu ở màn đăng nhập để tự đặt mật khẩu. Bạn không cần biết mật khẩu của họ.',
            ),
          ],
        ],
        if (a != null) ...[
          const SizedBox(height: 16),
          Text('Gia đình: ${a.home}', style: AppText.body),
          if (!a.verified) ...[const SizedBox(height: 4), Text('Chưa xác minh email nên chưa đăng nhập được.', style: AppText.small)],
        ],
        if (a != null && !_isMe && !_isOtherAdmin) ...[
          const SizedBox(height: 24),
          SecondaryButton(a.locked ? 'Mở khóa' : 'Khóa tài khoản', icon: a.locked ? LucideIcons.lockOpen : LucideIcons.lock, onPressed: busy ? null : () => _lock(a)),
          const SizedBox(height: 8),
          SecondaryButton('Xóa tài khoản', icon: LucideIcons.trash2, color: AppColors.danger, onPressed: busy ? null : () => _remove(a)),
        ],
      ],
    );
  }
}
