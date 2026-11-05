import 'package:flutter/services.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'data/session.dart';
import 'features/account/join_page.dart';
import 'features/account/login_page.dart';
import 'features/family_tab.dart';
import 'features/fridge_tab.dart';
import 'features/meals_tab.dart';
import 'features/offline_page.dart';
import 'features/shopping_tab.dart';
import 'ui/bottom_nav.dart';
import 'ui/overlays.dart';
import 'ui/theme.dart';

class DiChoApp extends StatefulWidget {
  const DiChoApp({super.key, required this.session, this.today});

  final Session session;

  /// Cố định "hôm nay" khi kiểm thử.
  final DateTime? today;

  @override
  State<DiChoApp> createState() => _DiChoAppState();
}

class _DiChoAppState extends State<DiChoApp> {
  final _navigator = GlobalKey<NavigatorState>();
  late final _lifecycle = AppLifecycleListener(onResume: widget.session.refreshQuietly);
  late Stage _stage = widget.session.stage;

  @override
  void initState() {
    super.initState();
    _lifecycle; // bắt đầu nghe ngay
    widget.session
      ..addListener(_onSession)
      ..start();
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSession);
    _lifecycle.dispose();
    super.dispose();
  }

  /// Đổi màn gốc thì đóng mọi màn con và bảng đang mở: chúng thuộc về phiên hoặc gia đình cũ.
  void _onSession() {
    if (_stage == widget.session.stage) return;
    setState(() => _stage = widget.session.stage);
    _navigator.currentState?.popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Đi chợ thông minh',
    navigatorKey: _navigator,
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    locale: const Locale('vi'),
    supportedLocales: const [Locale('vi')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: AnnotatedRegion<SystemUiOverlayStyle>(
      value: kSystemBars,
      child: _RootPage(session: widget.session, today: widget.today),
    ),
  );
}

class _RootPage extends StatelessWidget {
  const _RootPage({required this.session, this.today});

  final Session session;
  final DateTime? today;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) => switch (session.stage) {
      Stage.starting || Stage.offline => WaitingPage(session: session),
      Stage.signedOut => LoginPage(session: session),
      Stage.noHousehold => JoinPage(session: session),
      Stage.ready => HomeShell(session: session, today: today),
    },
  );
}

/// Bốn tab chính. Mỗi tab giữ nguyên trạng thái khi chuyển qua lại.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.session, this.today});

  final Session session;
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

  // Mỗi tab một nơi hiện thông báo, để thông báo nằm đúng tab và không che nút chính.
  final _messengers = [for (final _ in _items) GlobalKey<ScaffoldMessengerState>()];
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notice = mounted ? widget.session.takeNotice() : null;
      if (notice != null) showToastOn(_messengers.first.currentState!, notice);
    });
  }

  void _select(int index) {
    setState(() => _index = index);
    if (index == 3) widget.session.refreshQuietly(); // người khác có thể vừa chấp nhận lời mời
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Nút quay lại của Android: về tab đầu trước, rồi mới thoát app.
    canPop: _index == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _select(0);
    },
    child: Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          for (final (i, tab) in [
            const ShoppingTab(),
            const FridgeTab(),
            MealsTab(today: widget.today ?? DateTime.now()),
            FamilyTab(session: widget.session),
          ].indexed)
            ScaffoldMessenger(key: _messengers[i], child: tab),
        ],
      ),
      bottomNavigationBar: AppBottomNav(items: _items, index: _index, onChanged: _select),
    ),
  );
}
