import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api_client.dart';
import '../data/models.dart';
import '../data/session.dart';
import '../ui/buttons.dart';
import '../ui/form.dart';
import '../ui/inputs.dart';
import '../ui/overlays.dart';
import '../ui/panels.dart';
import '../ui/tab_page.dart';
import '../ui/tokens.dart';
import 'account/sign_out.dart';
import 'catalog/catalog_page.dart';
import 'not_ready.dart';

class FamilyTab extends StatelessWidget {
  const FamilyTab({super.key, required this.session});

  final Session session;

  Future<void> _try(BuildContext context, Future<void> Function() run, [String? done]) async {
    String? message = done;
    try {
      await run();
    } on ApiException catch (e) {
      message = e.message;
    }
    if (context.mounted && message != null) showToast(context, message);
  }

  Future<void> _remove(BuildContext context, Member m) async {
    final yes = await confirmSheet(
      context,
      title: 'Xóa ${m.name} khỏi gia đình?',
      message: '${m.name} sẽ không xem được danh sách và tủ lạnh của nhà nữa.',
      confirm: 'Xóa thành viên',
      cancel: 'Giữ lại',
      danger: true,
    );
    if (yes && context.mounted) await _try(context, () => session.removeMember(m), 'Đã xóa ${m.name}');
  }

  Future<void> _invite(BuildContext context) async {
    final sent = await showAppSheet<bool>(context, title: 'Mời thành viên', child: _InviteForm(session: session));
    if (sent == true && context.mounted) showToast(context, 'Đã gửi lời mời');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      if (session.stage != Stage.ready) return const SizedBox(); // đang chuyển sang màn khác
      final h = session.household;
      return TabPage(
        title: 'Gia đình',
        body: RefreshIndicator(
          color: AppColors.green,
          onRefresh: () => _try(context, session.refresh),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              Semantics(header: true, child: Text(h.name, style: AppText.section)),
              const SizedBox(height: 8),
              Panel(
                children: [
                  for (final (i, m) in h.members.indexed)
                    ListRow(
                      leading: _Avatar(m.name, AppColors.avatars[i % AppColors.avatars.length]),
                      title: m.name,
                      subtitle: m.email,
                      trailing: m.isOwner
                          ? Text('Chủ hộ', style: AppText.small.copyWith(color: AppColors.onSun, fontWeight: FontWeight.w600))
                          : h.isOwner
                          ? AppIconButton(icon: LucideIcons.x, label: 'Xóa ${m.name} khỏi gia đình', color: AppColors.muted, size: 20, onPressed: () => _remove(context, m))
                          : null,
                    ),
                  for (final p in h.pending)
                    ListRow(
                      leading: const CircleAvatar(
                        radius: 20,
                        backgroundColor: AppColors.neutral,
                        foregroundColor: AppColors.muted,
                        child: Icon(LucideIcons.mail, size: 20),
                      ),
                      title: p.email,
                      subtitle: 'Đang chờ chấp nhận',
                      trailing: h.isOwner ? LinkButton('Hủy', onPressed: () => _try(context, () => session.cancelInvite(p), 'Đã hủy lời mời')) : null,
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Semantics(header: true, child: Text('Cài đặt', style: AppText.section)),
              const SizedBox(height: 8),
              Panel(
                children: [
                  ListRow(
                    leading: const _RowIcon(LucideIcons.bell),
                    title: 'Nhắc hết hạn',
                    subtitle: 'Trước ${h.warnDays} ngày',
                    showChevron: true,
                    onTap: notReady(context, 'Nhắc hết hạn'),
                  ),
                  if (session.me.isAdmin)
                    ListRow(
                      leading: const _RowIcon(LucideIcons.tags),
                      title: 'Danh mục thực phẩm',
                      subtitle: 'Chỉ quản trị viên thấy mục này',
                      showChevron: true,
                      onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => CatalogPage(api: session.api))),
                    ),
                  ListRow(leading: const _RowIcon(LucideIcons.logOut), title: 'Đăng xuất', onTap: () => askSignOut(context, session)),
                ],
              ),
            ],
          ),
        ),
        action: h.isOwner ? PrimaryButton('Mời thành viên', icon: LucideIcons.plus, onPressed: () => _invite(context)) : null,
      );
    },
  );
}

class _InviteForm extends StatefulWidget {
  const _InviteForm({required this.session});

  final Session session;

  @override
  State<_InviteForm> createState() => _InviteFormState();
}

class _InviteFormState extends State<_InviteForm> with FormSubmit {
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() => submit({'email': checkEmail(_email.text)}, () async {
    await widget.session.invite(_email.text.trim());
    if (mounted) Navigator.of(context).pop(true);
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ...formErrorBox,
      LabeledField(
        label: 'Email người được mời',
        hint: 'ten@gmail.com',
        controller: _email,
        error: errors['email'],
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.done,
        onChanged: (_) => clearError('email'),
        onSubmitted: (_) => _send(),
      ),
      const SizedBox(height: 16),
      Text('Họ cần có tài khoản và bấm chấp nhận thì mới vào gia đình.', style: AppText.small),
      const SizedBox(height: 16),
      PrimaryButton('Gửi lời mời', busy: busy, onPressed: _send),
    ],
  );
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.name, this.color);

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      radius: 20,
      backgroundColor: color,
      child: Text(name.characters.first.toUpperCase(), textScaler: TextScaler.noScaling, style: AppText.section.copyWith(fontSize: 16)),
    ),
  );
}

class _RowIcon extends StatelessWidget {
  const _RowIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => Icon(icon, size: 22, color: AppColors.ink);
}
