import 'package:flutter/widgets.dart';
import 'package:lucide_flutter/lucide_flutter.dart';

import '../ui/buttons.dart';
import '../ui/states.dart';
import '../ui/tab_page.dart';
import 'not_ready.dart';

class ShoppingTab extends StatelessWidget {
  const ShoppingTab({super.key});

  @override
  Widget build(BuildContext context) => TabPage(
    title: 'Đi chợ',
    body: const EmptyState(
      art: ['raumuong', 'caloc', 'tao'],
      title: 'Chưa có danh sách nào',
      message: 'Tạo danh sách đầu tiên, chọn nhanh những món nhà hay mua.',
    ),
    action: PrimaryButton('Tạo danh sách', icon: LucideIcons.plus, onPressed: notReady(context, 'Tạo danh sách')),
  );
}
