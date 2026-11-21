import 'package:flutter/services.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'data/dates.dart';
import 'data/home_store.dart';
import 'data/session.dart';
import 'features/account/join_page.dart';
import 'features/account/login_page.dart';
import 'features/family_tab.dart';
import 'features/fridge/fridge_tab.dart';
import 'features/meals/meals_tab.dart';
import 'features/meals/plan_dates_page.dart';
import 'features/meals/plan_needs_page.dart';
import 'features/offline_page.dart';
import 'features/shopping/shopping_tab.dart';
import 'ui/bottom_nav.dart';
import 'ui/overlays.dart';
import 'ui/theme.dart';

class DiChoApp extends StatefulWidget {
  const DiChoApp({super.key, required this.session, this.now = DateTime.now});

  final Session session;

  /// Đồng hồ của máy; kiểm thử thay bằng giờ cố định.
  final DateTime Function() now;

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
      child: _RootPage(session: widget.session, now: widget.now),
    ),
  );
}

class _RootPage extends StatelessWidget {
  const _RootPage({required this.session, required this.now});

  final Session session;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) => switch (session.stage) {
      Stage.starting || Stage.offline => WaitingPage(session: session),
      Stage.signedOut => LoginPage(session: session),
      Stage.noHousehold => JoinPage(session: session),
      Stage.ready => HomeShell(session: session, now: now),
    },
  );
}

/// Bốn tab chính. Mỗi tab giữ nguyên trạng thái khi chuyển qua lại.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.session, required this.now});

  final Session session;
  final DateTime Function() now;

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
  final _shopping = GlobalKey<ShoppingTabState>(), _meals = GlobalKey<MealsTabState>();
  late final _today = Today(widget.now);
  late final _store = HomeStore(
    widget.session.api,
    widget.session.local,
    owner: '${widget.session.me.id}-${widget.session.household.id}',
    onLeftHousehold: widget.session.refreshQuietly,
  );
  late final AppLifecycleListener _lifecycle;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _store.start();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _today.check();
        _store.refreshQuietly();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notice = mounted ? widget.session.takeNotice() : null;
      if (notice != null) showToastOn(_messengers.first.currentState!, notice);
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _store.dispose();
    _today.dispose();
    super.dispose();
  }

  void _select(int index) {
    setState(() => _index = index);
    // Người khác trong nhà có thể vừa đổi gì đó.
    if (index == 0 || index == 2) _store.refreshQuietly();
    if (index == 1) _refreshFridge().ignore();
    if (index == 3) widget.session.refreshQuietly();
  }

  /// Tạo danh sách mua từ kế hoạch, mở được từ hai tab; xong thì về đúng tab có kết quả.
  Future<void> _fromPlan() async {
    final done = await Navigator.of(context).push<PlanDone>(MaterialPageRoute(builder: (_) => PlanDatesPage(store: _store, today: _today.value)));
    if (done == null || !mounted) return;
    if (done.listId case final id?) {
      _select(0);
      _shopping.currentState!.openSaved(id);
    } else if (done.openPlan) {
      _select(2);
      _meals.currentState!.showPlan();
    }
  }

  /// Ngưỡng nhắc hạn nằm trong dữ liệu gia đình nên lấy lại cả hai.
  Future<void> _refreshFridge() async {
    widget.session.refreshQuietly().ignore();
    await _store.refresh();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Nút quay lại của Android: về tab đầu trước, rồi mới thoát app.
    canPop: _index == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _select(0);
    },
    child: Scaffold(
      body: ValueListenableBuilder(
        valueListenable: _today,
        builder: (context, today, _) => IndexedStack(
          index: _index,
          children: [
            for (final (i, tab) in [
              ShoppingTab(key: _shopping, store: _store, today: _today, onFromPlan: _fromPlan),
              ListenableBuilder(
                listenable: widget.session,
                builder: (context, _) => widget.session.stage != Stage.ready
                    ? const SizedBox() // đang chuyển sang màn khác
                    : FridgeTab(store: _store, today: today, warnDays: widget.session.household.warnDays, onRefresh: _refreshFridge),
              ),
              MealsTab(key: _meals, store: _store, today: today, onFromPlan: _fromPlan),
              FamilyTab(session: widget.session, store: _store),
            ].indexed)
              ScaffoldMessenger(key: _messengers[i], child: tab),
          ],
        ),
      ),
      bottomNavigationBar: AppBottomNav(items: _items, index: _index, onChanged: _select),
    ),
  );
}
