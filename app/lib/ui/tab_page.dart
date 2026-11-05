import 'package:material_ui/material_ui.dart';

import 'headers.dart';
import 'tokens.dart';

/// Khung chung của bốn tab: đầu trang, nội dung, nút việc chính ở dưới.
/// Nút chính nằm ở bottomNavigationBar của Scaffold riêng để thông báo nổi lên phía trên, không che nút.
class TabPage extends StatelessWidget {
  const TabPage({super.key, required this.title, required this.body, this.action});

  final String title;
  final Widget body;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(children: [TabHeader(title), Expanded(child: body)]),
    bottomNavigationBar: action == null ? null : BottomAction(child: action!),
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
