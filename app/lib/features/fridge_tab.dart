import 'package:flutter/widgets.dart';
import 'package:lucide_flutter/lucide_flutter.dart';

import '../data/server_status.dart';
import '../ui/buttons.dart';
import '../ui/states.dart';
import '../ui/tab_page.dart';
import 'not_ready.dart';

class FridgeTab extends StatelessWidget {
  const FridgeTab({super.key, required this.server});

  final ServerStatus server;

  @override
  Widget build(BuildContext context) => TabPage(
    title: 'Tủ lạnh',
    server: server,
    body: const EmptyState(
      art: ['sua', 'thitbo', 'carot'],
      title: 'Tủ chưa có gì',
      message: 'Món mua xong sẽ tự vào đây. Đồ đang có sẵn thì cất vào một lần cho\u00A0đủ.',
    ),
    action: PrimaryButton('Cất đồ vào tủ', icon: LucideIcons.plus, onPressed: notReady(context, 'Cất đồ vào tủ')),
  );
}
