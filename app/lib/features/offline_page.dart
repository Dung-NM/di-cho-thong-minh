import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../data/session.dart';
import '../ui/buttons.dart';
import '../ui/headers.dart';
import '../ui/states.dart';
import '../ui/tab_page.dart';
import '../ui/tokens.dart';

/// Mở app mà chưa lấy được dữ liệu: đang tải, hoặc không tới được máy chủ.
class WaitingPage extends StatelessWidget {
  const WaitingPage({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        const TabHeader('Đi chợ thông minh'),
        Expanded(
          child: session.stage == Stage.offline
              ? EmptyState(icon: LucideIcons.wifiOff, title: 'Chưa kết nối được', message: session.offlineMessage)
              : Center(child: Semantics(label: 'Đang tải', child: const CircularProgressIndicator(color: AppColors.green))),
        ),
      ],
    ),
    bottomNavigationBar: session.stage == Stage.offline
        ? BottomAction(child: SafeArea(top: false, child: PrimaryButton('Thử lại', icon: LucideIcons.refreshCw, onPressed: session.retry)))
        : null,
  );
}
