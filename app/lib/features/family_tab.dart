import 'package:flutter/widgets.dart';
import 'package:lucide_flutter/lucide_flutter.dart';

import '../data/server_status.dart';
import '../ui/buttons.dart';
import '../ui/panels.dart';
import '../ui/tab_page.dart';
import '../ui/tokens.dart';
import 'not_ready.dart';

class FamilyTab extends StatelessWidget {
  const FamilyTab({super.key, required this.server});

  final ServerStatus server;

  @override
  Widget build(BuildContext context) => TabPage(
    title: 'Gia đình',
    server: server,
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Semantics(header: true, child: Text('Thành viên', style: AppText.section)),
        const SizedBox(height: 8),
        const Panel(
          children: [ListRow(leading: _RowIcon(LucideIcons.users), title: 'Chưa có thành viên nào', subtitle: 'Mời người nhà vào để cùng xem một danh\u00A0sách.')],
        ),
        const SizedBox(height: 20),
        Semantics(header: true, child: Text('Cài đặt', style: AppText.section)),
        const SizedBox(height: 8),
        Panel(
          children: [
            ListRow(leading: const _RowIcon(LucideIcons.bell), title: 'Nhắc hết hạn', subtitle: 'Trước 3 ngày', showChevron: true, onTap: notReady(context, 'Nhắc hết hạn')),
            ListRow(
              leading: const _RowIcon(LucideIcons.tags),
              title: 'Danh mục thực phẩm',
              subtitle: 'Chỉ quản trị viên thấy mục này',
              showChevron: true,
              onTap: notReady(context, 'Danh mục thực phẩm'),
            ),
          ],
        ),
      ],
    ),
    action: PrimaryButton('Mời thành viên', icon: LucideIcons.plus, onPressed: notReady(context, 'Mời thành viên')),
  );
}

class _RowIcon extends StatelessWidget {
  const _RowIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => Icon(icon, size: 22, color: AppColors.ink);
}
