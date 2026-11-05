import 'package:flutter/widgets.dart';
import 'package:lucide_flutter/lucide_flutter.dart';

import '../ui/buttons.dart';
import '../ui/states.dart';
import '../ui/tab_page.dart';
import 'not_ready.dart';

class FridgeTab extends StatelessWidget {
  const FridgeTab({super.key});

  @override
  Widget build(BuildContext context) => TabPage(
    title: 'Tủ lạnh',
    body: const EmptyState(
      art: ['sua', 'thitbo', 'carot'],
      title: 'Tủ chưa có gì',
      message: 'Món mua xong sẽ tự vào đây. Đồ đang có sẵn thì cất vào một lần cho\u00A0đủ.',
    ),
    action: PrimaryButton('Cất đồ vào tủ', icon: LucideIcons.plus, onPressed: notReady(context, 'Cất đồ vào tủ')),
  );
}
