import 'package:flutter/foundation.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api_client.dart';
import '../data/eating.dart';
import '../data/home_store.dart';
import '../data/models.dart';
import '../data/session.dart';
import '../ui/avatar.dart';
import '../ui/buttons.dart';
import '../ui/closing.dart';
import '../ui/form.dart';
import '../ui/inputs.dart';
import '../ui/overlays.dart';
import '../ui/panels.dart';
import '../ui/tab_page.dart';
import '../ui/tokens.dart';
import 'account/sign_out.dart';
import 'admin/accounts_page.dart';
import 'admin/health_page.dart';
import 'admin/reviews_page.dart';
import 'catalog/catalog_page.dart';
import 'eating/eating_page.dart';
import 'meals/recipe_admin.dart';
import 'stats/stats_page.dart';

class FamilyTab extends StatelessWidget {
  const FamilyTab({super.key, required this.session, required this.store, required this.muted, required this.onUnmute});

  final Session session;
  final HomeStore store;

  /// Điện thoại đang không cho hiện thông báo, nên có nhắc cũng không ai thấy.
  final ValueListenable<bool> muted;
  final VoidCallback onUnmute;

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

  Future<void> _warnDays(BuildContext context, int days) async {
    final saved = await showAppSheet<int>(context, title: 'Nhắc hết hạn', child: _WarnDaysForm(session: session, days: days));
    if (saved != null && context.mounted) showToast(context, 'Đã đổi thành nhắc trước $saved ngày');
  }

  Future<void> _eating(BuildContext context, Eater me) async {
    final saved = await Navigator.of(context, rootNavigator: true).push<bool>(MaterialPageRoute(builder: (_) => EatingPage(store: store, me: me)));
    if (saved == true && context.mounted) showToast(context, 'Đã lưu cách ăn uống của bạn');
  }

  Eater? _eater(int userId) => store.eaters.where((e) => e.userId == userId).firstOrNull;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([session, store, muted]),
    builder: (context, _) {
      if (session.stage != Stage.ready) return const SizedBox(); // đang chuyển sang màn khác
      final h = session.household, me = _eater(session.me.id), catalog = store.fridge?.catalog;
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
                      leading: Avatar(m.name, AppColors.avatars[i % AppColors.avatars.length]),
                      title: m.name,
                      subtitle: m.email,
                      detail: catalog == null || _eater(m.id)?.summary(catalog) == null ? null : Text(_eater(m.id)!.summary(catalog)!, style: AppText.small.copyWith(color: AppColors.ink)),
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
              const SizedBox(height: 12),
              Panel(
                children: [
                  ListRow(
                    leading: const _RowIcon(LucideIcons.chartColumn),
                    title: 'Thống kê',
                    subtitle: 'Chi tiêu, món hay dùng, đồ bỏ đi',
                    showChevron: true,
                    onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => StatsPage(store: store))),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Semantics(header: true, child: Text('Cài đặt', style: AppText.section)),
              const SizedBox(height: 8),
              Panel(
                children: [
                  if (me != null)
                    ListRow(leading: const _RowIcon(LucideIcons.utensils), title: 'Ăn uống của tôi', subtitle: 'Dị ứng, món không ăn, ý thích', showChevron: true, onTap: () => _eating(context, me)),
                  ListRow(
                    leading: const _RowIcon(LucideIcons.bell),
                    title: 'Nhắc hết hạn',
                    subtitle: h.isOwner ? 'Trước ${h.warnDays} ngày' : 'Trước ${h.warnDays} ngày, chủ hộ đổi được',
                    showChevron: h.isOwner,
                    onTap: h.isOwner ? () => _warnDays(context, h.warnDays) : null,
                  ),
                  if (muted.value)
                    ListRow(
                      leading: const _RowIcon(LucideIcons.bellOff),
                      title: 'Điện thoại đang tắt thông báo',
                      subtitle: 'Bạn sẽ không được nhắc đồ sắp hết hạn',
                      trailing: LinkButton('Bật', semanticLabel: 'Bật thông báo', onPressed: onUnmute),
                    ),
                  ListRow(leading: const _RowIcon(LucideIcons.logOut), title: 'Đăng xuất', onTap: () => askSignOut(context, session, waiting: store.waiting)),
                ],
              ),
              if (session.me.isAdmin) ...[
                const SizedBox(height: 20),
                Semantics(header: true, child: Text('Quản trị', style: AppText.section)),
                Text('Chỉ quản trị viên thấy phần này', style: AppText.small),
                const SizedBox(height: 8),
                Panel(
                  children: [
                    for (final (icon, title, page) in [
                      (LucideIcons.tags, 'Danh mục thực phẩm', () => CatalogPage(api: session.api)),
                      (LucideIcons.bookOpen, 'Công thức có sẵn', () => SharedRecipesPage(api: session.api, store: store)),
                      (LucideIcons.listChecks, 'Duyệt nội dung', () => ReviewsPage(api: session.api, store: store)),
                      (LucideIcons.userCog, 'Tài khoản', () => AccountsPage(session: session)),
                      (LucideIcons.gauge, 'Hiệu suất máy chủ', () => HealthPage(api: session.api)),
                    ])
                      ListRow(leading: _RowIcon(icon), title: title, showChevron: true, onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => page()))),
                  ],
                ),
              ],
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
    close(true);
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

/// BR-04: từ 1 đến 14 ngày, chỉ chủ hộ đổi được.
class _WarnDaysForm extends StatefulWidget {
  const _WarnDaysForm({required this.session, required this.days});

  final Session session;
  final int days;

  @override
  State<_WarnDaysForm> createState() => _WarnDaysFormState();
}

class _WarnDaysFormState extends State<_WarnDaysForm> with FormSubmit {
  late int _days = widget.days;

  Future<void> _save() => submit({}, () async {
    await widget.session.setWarnDays(_days);
    close(_days);
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ...formErrorBox,
      SettingLine(
        label: 'Nhắc trước',
        child: QuantityStepper(
          value: '$_days ngày',
          minusLabel: 'Giảm số ngày',
          plusLabel: 'Tăng số ngày',
          onMinus: _days > 1 ? () => setState(() => _days--) : null,
          onPlus: _days < 14 ? () => setState(() => _days++) : null,
        ),
      ),
      const SizedBox(height: 8),
      Text(kIsWeb ? 'Chọn từ 1 đến 14 ngày. Món còn từng ấy ngày trở xuống được đánh dấu sắp hết hạn trong tủ.' : 'Chọn từ 1 đến 14 ngày. Khoảng 8 giờ sáng, mỗi người trong nhà nhận nhiều nhất một thông báo, gộp hết các món sắp hết hạn.', style: AppText.small),
      const SizedBox(height: 16),
      PrimaryButton('Lưu', busy: busy, onPressed: _save),
    ],
  );
}

class _RowIcon extends StatelessWidget {
  const _RowIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => Icon(icon, size: 22, color: AppColors.ink);
}
