import 'package:flutter/services.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'data/dates.dart';
import 'data/home_store.dart';
import 'data/reminder.dart';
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
import 'ui/phone_frame.dart';
import 'ui/theme.dart';

class DiChoApp extends StatefulWidget {
  const DiChoApp({super.key, required this.session, this.reminders = const NoReminders(), this.now = DateTime.now, this.live = false});

  final Session session;
  final Reminders reminders;

  /// Đồng hồ của máy; kiểm thử thay bằng giờ cố định.
  final DateTime Function() now;

  /// Luôn chờ sẵn thay đổi của người khác. Kiểm thử tắt đi vì vòng chờ này không bao giờ xong.
  final bool live;

  @override
  State<DiChoApp> createState() => _DiChoAppState();
}

class _DiChoAppState extends State<DiChoApp> {
  final _navigator = GlobalKey<NavigatorState>();
  final _routes = RouteObserver<ModalRoute<Object?>>();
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
    // Chỉ nhắc khi có người đăng nhập và đang ở trong một gia đình.
    if (_stage == Stage.ready) widget.reminders.turnOn().ignore();
    if (_stage == Stage.signedOut || _stage == Stage.noHousehold) widget.reminders.turnOff().ignore();
    _navigator.currentState?.popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Đi chợ thông minh',
    navigatorKey: _navigator,
    navigatorObservers: [_routes],
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    scrollBehavior: const AppScrollBehavior(),
    builder: (context, child) => PhoneFrame(child: child!),
    locale: const Locale('vi'),
    supportedLocales: const [Locale('vi')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: AnnotatedRegion<SystemUiOverlayStyle>(
      value: kSystemBars,
      child: _RootPage(session: widget.session, reminders: widget.reminders, routes: _routes, now: widget.now, live: widget.live),
    ),
  );
}

class _RootPage extends StatelessWidget {
  const _RootPage({required this.session, required this.reminders, required this.routes, required this.now, required this.live});

  final Session session;
  final Reminders reminders;
  final RouteObserver<ModalRoute<Object?>> routes;
  final DateTime Function() now;
  final bool live;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) => switch (session.stage) {
      Stage.starting || Stage.offline => WaitingPage(session: session),
      Stage.signedOut => LoginPage(session: session),
      Stage.noHousehold => JoinPage(session: session),
      Stage.ready => HomeShell(session: session, reminders: reminders, routes: routes, now: now, live: live),
    },
  );
}

/// Bốn tab chính. Mỗi tab giữ nguyên trạng thái khi chuyển qua lại.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.session, required this.reminders, required this.routes, required this.now, required this.live});

  final Session session;
  final Reminders reminders;

  /// Báo khi màn đang che bốn tab vừa đóng.
  final RouteObserver<ModalRoute<Object?>> routes;
  final DateTime Function() now;
  final bool live;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with RouteAware {
  static const _items = <NavItem>[
    (label: 'Đi chợ', icon: LucideIcons.shoppingBasket),
    (label: 'Tủ lạnh', icon: LucideIcons.refrigerator),
    (label: 'Bữa ăn', icon: LucideIcons.utensils),
    (label: 'Gia đình', icon: LucideIcons.users),
  ];

  // Mỗi tab một nơi hiện thông báo, để thông báo nằm đúng tab và không che nút chính.
  final _messengers = [for (final _ in _items) GlobalKey<ScaffoldMessengerState>()];
  final _shopping = GlobalKey<ShoppingTabState>(), _fridge = GlobalKey<FridgeTabState>(), _meals = GlobalKey<MealsTabState>();
  late final _today = Today(widget.now);
  late final _store = HomeStore(
    widget.session.api,
    widget.session.local,
    owner: homeOwner(widget.session.me, widget.session.household),
    onLeftHousehold: widget.session.refreshQuietly,
    onOthersChanged: widget.session.refreshQuietly, // có thể là người vào nhà, ra khỏi nhà hay số ngày nhắc
  );
  late final AppLifecycleListener _lifecycle;
  int _index = 0;

  /// Điện thoại đang không cho app hiện thông báo.
  final _muted = ValueNotifier(false);
  ReminderStatus? _status;

  @override
  void initState() {
    super.initState();
    _store
      ..addListener(_offerReminders)
      ..start();
    _lifecycle = AppLifecycleListener(
      onHide: _store.stopWatching,
      onShow: _watch, // cửa sổ web hiện lại mà chưa bấm vào thì chưa có onResume
      onResume: () {
        _today.check();
        _store.refreshQuietly();
        _checkReminders(); // có thể vừa bật tắt trong cài đặt của máy
      },
    );
    _watch();
    widget.reminders.opened.addListener(_onReminder);
    _onReminder();
    _checkReminders();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notice = mounted ? widget.session.takeNotice() : null;
      if (notice != null) showToastOn(_messengers.first.currentState!, notice);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.routes.subscribe(this, ModalRoute.of(context)!);
  }

  void _watch() {
    if (widget.live) _store.watch().ignore();
  }

  @override
  void didPopNext() => _offerReminders();

  // ---------- Nhắc hết hạn ----------

  Future<void> _checkReminders() async {
    final status = await widget.reminders.status();
    if (!mounted) return;
    _status = status;
    _muted.value = !status.allowed;
    _offerReminders();
  }

  /// Mời bật thông báo một lần duy nhất, khi tủ đã có món có hạn và không có gì đang mở che bốn tab.
  Future<void> _offerReminders() async {
    final status = _status;
    if (!mounted || status == null || status.allowed || !status.canAsk || status.offered) return;
    if (!ModalRoute.of(context)!.isCurrent || !(_store.fridge?.items.any((i) => i.expiresOn != null) ?? false)) return;
    _status = (allowed: false, canAsk: true, offered: true);
    await widget.reminders.markOffered();
    if (!mounted) return;
    final yes = await confirmSheet(
      context,
      title: 'Nhắc khi đồ sắp hết hạn?',
      message: 'Buổi sáng, app gộp mọi món sắp hết hạn vào một thông báo. Hôm nào không có món nào thì không báo.',
      confirm: 'Bật thông báo',
      cancel: 'Không cần',
    );
    if (yes) await _enableReminders();
  }

  Future<void> _enableReminders() async {
    await widget.reminders.enable();
    await _checkReminders();
  }

  /// Bấm vào thông báo: tới đúng các món sắp hết hạn trong tủ.
  Future<void> _onReminder() async {
    if (!await widget.reminders.takeOpened() || !mounted) return;
    // Đóng các màn đang che, dừng lại ở màn có thứ chưa lưu để người dùng tự quyết.
    Navigator.of(context).popUntil((route) => route.isFirst || route.popDisposition == RoutePopDisposition.doNotPop);
    _today.check(); // app có thể đang mở từ hôm trước
    _select(1);
    _fridge.currentState!.showExpiring();
  }

  @override
  void dispose() {
    widget.routes.unsubscribe(this);
    widget.reminders.opened.removeListener(_onReminder);
    _muted.dispose();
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
                    : FridgeTab(key: _fridge, store: _store, today: today, warnDays: widget.session.household.warnDays, onRefresh: _refreshFridge),
              ),
              MealsTab(key: _meals, store: _store, today: today, onFromPlan: _fromPlan),
              FamilyTab(session: widget.session, store: _store, muted: _muted, onUnmute: _enableReminders),
            ].indexed)
              ScaffoldMessenger(key: _messengers[i], child: tab),
          ],
        ),
      ),
      bottomNavigationBar: AppBottomNav(items: _items, index: _index, onChanged: _select),
    ),
  );
}
