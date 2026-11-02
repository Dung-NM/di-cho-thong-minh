import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../data/server_status.dart';
import 'buttons.dart';
import 'headers.dart';
import 'states.dart';
import 'tokens.dart';

/// Khung chung của bốn tab: đầu trang, nội dung, nút việc chính ở dưới.
/// Khi chưa nối được máy chủ thì thay nội dung bằng lời báo và nút thử lại.
/// Nút chính nằm ở bottomNavigationBar của Scaffold riêng để thông báo nổi lên phía trên, không che nút.
class TabPage extends StatelessWidget {
  const TabPage({super.key, required this.title, required this.server, required this.body, this.action});

  final String title;
  final ServerStatus server;
  final Widget body;
  final Widget? action;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: server,
    builder: (context, _) => Scaffold(
      body: Column(
        children: [
          TabHeader(title),
          Expanded(
            child: switch (server.state) {
              ServerState.checking => Center(
                child: Semantics(
                  label: 'Đang tải',
                  child: const CircularProgressIndicator(color: AppColors.green),
                ),
              ),
              ServerState.unreachable => EmptyState(icon: LucideIcons.wifiOff, title: 'Chưa kết nối được', message: server.message),
              ServerState.ready => body,
            },
          ),
        ],
      ),
      bottomNavigationBar: switch (server.state) {
        ServerState.unreachable => BottomAction(
          child: PrimaryButton('Thử lại', icon: LucideIcons.refreshCw, onPressed: server.check),
        ),
        ServerState.ready when action != null => BottomAction(child: action!),
        _ => null,
      },
    ),
  );
}

/// Vùng ghim dưới cùng cho nút chính, luôn trong tầm ngón cái.
class BottomAction extends StatelessWidget {
  const BottomAction({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
    decoration: const BoxDecoration(
      color: AppColors.ground,
      border: Border(top: BorderSide(color: AppColors.divider)),
    ),
    child: child,
  );
}
