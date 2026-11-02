import 'package:flutter/services.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'data/api_client.dart';
import 'data/server_status.dart';
import 'features/family_tab.dart';
import 'features/fridge_tab.dart';
import 'features/meals_tab.dart';
import 'features/shopping_tab.dart';
import 'ui/bottom_nav.dart';
import 'ui/theme.dart';

class DiChoApp extends StatefulWidget {
  const DiChoApp({super.key, required this.api, this.today});

  final ApiClient api;

  /// Cố định "hôm nay" khi kiểm thử.
  final DateTime? today;

  @override
  State<DiChoApp> createState() => _DiChoAppState();
}

class _DiChoAppState extends State<DiChoApp> {
  late final _server = ServerStatus(widget.api)..check();

  @override
  void dispose() {
    _server.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Đi chợ thông minh',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    locale: const Locale('vi'),
    supportedLocales: const [Locale('vi')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: HomeShell(server: _server, today: widget.today),
  );
}

/// Bốn tab chính. Mỗi tab giữ nguyên trạng thái khi chuyển qua lại.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.server, this.today});

  final ServerStatus server;
  final DateTime? today;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _items = <NavItem>[
    (label: 'Đi chợ', icon: LucideIcons.shoppingBasket),
    (label: 'Tủ lạnh', icon: LucideIcons.refrigerator),
    (label: 'Bữa ăn', icon: LucideIcons.utensils),
    (label: 'Gia đình', icon: LucideIcons.users),
  ];

  int _index = 0;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: kSystemBars,
    child: PopScope(
      // Nút quay lại của Android: về tab đầu trước, rồi mới thoát app.
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _index = 0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            for (final tab in [
              ShoppingTab(server: widget.server),
              FridgeTab(server: widget.server),
              MealsTab(server: widget.server, today: widget.today ?? DateTime.now()),
              FamilyTab(server: widget.server),
            ])
              ScaffoldMessenger(child: tab), // thông báo của tab nào hiện trong tab đó
          ],
        ),
        bottomNavigationBar: AppBottomNav(items: _items, index: _index, onChanged: (i) => setState(() => _index = i)),
      ),
    ),
  );
}
