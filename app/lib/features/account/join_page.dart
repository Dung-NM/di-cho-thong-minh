import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/models.dart';
import '../../data/push.dart';
import '../../data/reminder.dart';
import '../../data/session.dart';
import '../../ui/buttons.dart';
import '../../ui/form.dart';
import '../../ui/headers.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/panels.dart';
import '../../ui/tokens.dart';
import 'login_page.dart' show showNoticeAfterBuild;
import 'sign_out.dart';

/// Đã đăng nhập nhưng chưa ở gia đình nào: nhận lời mời hoặc tạo gia đình mới.
class JoinPage extends StatefulWidget {
  const JoinPage({super.key, required this.session, this.reminders = const NoReminders(), this.push = const NoPush()});

  final Session session;
  final Reminders reminders;
  final Push push;

  @override
  State<JoinPage> createState() => _JoinPageState();
}

class _JoinPageState extends State<JoinPage> with FormSubmit {
  final _name = TextEditingController();

  /// Việc đang chờ máy chủ, để chỉ đúng nút vừa bấm quay tròn.
  String? _doing;

  /// Có lời mời thì báo được, chỉ còn thiếu quyền hiện thông báo.
  bool _canNotify = false;

  @override
  void initState() {
    super.initState();
    showNoticeAfterBuild(this, widget.session);
    _checkNotify();
  }

  Future<void> _checkNotify() async {
    final status = await widget.reminders.status();
    if (mounted) setState(() => _canNotify = !status.allowed && status.canAsk);
  }

  Future<void> _notify() async {
    await widget.reminders.enable();
    await _checkNotify();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _run(String what, Map<String, String?> check, Future<void> Function() run) async {
    if (busy) return;
    _doing = what;
    await submit(check, run);
  }

  Future<void> _create() => _run('create', {'name': checkFilled(_name.text, 'Đặt tên cho gia đình')}, () => widget.session.createHousehold(_name.text));

  Future<void> _decline(ReceivedInvite invite) => _run('decline${invite.id}', {}, () async {
    await widget.session.declineInvite(invite);
    if (mounted) showToast(context, 'Đã từ chối lời mời');
  });

  Future<void> _reload() async {
    try {
      await widget.session.refresh();
      if (mounted && widget.session.invites.isEmpty) showToast(context, 'Chưa có lời mời nào');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final invites = widget.session.invites;
    return Scaffold(
      body: Column(
        children: [
          PageHeader('Vào gia đình', canGoBack: false, trailing: LinkButton('Đăng xuất', onPressed: () => askSignOut(context, widget.session))),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.green,
              onRefresh: _reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                children: [
                  ...formErrorBox,
                  for (final invite in invites) Padding(padding: const EdgeInsets.only(bottom: 16), child: _inviteCard(invite)),
                  if (invites.isEmpty) ...[
                    Text('Người nhà đã có gia đình trên app? Nhờ họ mời ${widget.session.me.email}, lời mời sẽ hiện ở đây.', style: AppText.body),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Transform.translate(offset: const Offset(-8, 0), child: LinkButton('Xem có lời mời chưa', onPressed: _reload)),
                    ),
                    if (_canNotify && widget.push.isOn)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Transform.translate(offset: const Offset(-8, 0), child: LinkButton('Báo cho tôi khi có lời mời', onPressed: _notify)),
                      ),
                    const SizedBox(height: 8),
                  ],
                  Semantics(header: true, child: Text('Hoặc tạo gia đình mới', style: AppText.section)),
                  const SizedBox(height: 16),
                  LabeledField(
                    label: 'Tên gia đình',
                    hint: 'Nhà mình',
                    controller: _name,
                    error: errors['name'],
                    textInputAction: TextInputAction.done,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => clearError('name'),
                    onSubmitted: (_) => _create(),
                  ),
                  const SizedBox(height: 16),
                  Text('Bạn sẽ là chủ hộ và mời được người khác. Mỗi người chỉ ở trong một gia đình.', style: AppText.small),
                  const SizedBox(height: 16),
                  SecondaryButton('Tạo gia đình', busy: busy && _doing == 'create', onPressed: busy ? null : _create),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _inviteCard(ReceivedInvite invite) {
    const strong = TextStyle(fontWeight: FontWeight.w700);
    return Panel(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const CircleAvatar(radius: 24, backgroundColor: AppColors.sunSoft, foregroundColor: AppColors.onSun, child: Icon(LucideIcons.users, size: 24)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: invite.invitedBy, style: strong),
                          const TextSpan(text: ' mời bạn vào gia đình '),
                          TextSpan(text: invite.householdName, style: strong),
                        ],
                      ),
                      style: AppText.body,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              PrimaryButton(
                'Vào gia đình này',
                busy: busy && _doing == 'accept${invite.id}',
                onPressed: busy ? null : () => _run('accept${invite.id}', {}, () => widget.session.acceptInvite(invite)),
              ),
              const SizedBox(height: 14),
              SecondaryButton('Từ chối', busy: busy && _doing == 'decline${invite.id}', onPressed: busy ? null : () => _decline(invite)),
            ],
          ),
        ),
      ],
    );
  }
}
