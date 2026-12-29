import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:di_cho_thong_minh/app.dart';
import 'package:di_cho_thong_minh/data/api_client.dart';
import 'package:di_cho_thong_minh/data/dates.dart';
import 'package:di_cho_thong_minh/data/local_store.dart';
import 'package:di_cho_thong_minh/data/push.dart';
import 'package:di_cho_thong_minh/data/reminder.dart';
import 'package:di_cho_thong_minh/data/session.dart';
import 'package:di_cho_thong_minh/data/token_store.dart';
import 'package:di_cho_thong_minh/ui/inputs.dart';
import 'package:di_cho_thong_minh/ui/theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

/// Chủ Nhật 27/12/2026: bảy ngày tới vắt qua cuối năm, dễ lộ lỗi tính ngày.
final kToday = DateTime(2026, 12, 27, 9);

http.Response jsonResponse(Object body, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), status);

Map<String, dynamic> snapshot({String name = 'Lan', bool isAdmin = false, Map<String, dynamic>? household, List<Map<String, dynamic>> invites = const []}) => {
  'me': {'id': 1, 'name': name, 'email': 'lan@example.com', 'isAdmin': isAdmin},
  'household': household,
  'invites': invites,
};

Map<String, dynamic> member(int id, String name, {bool isOwner = false}) => {'id': id, 'name': name, 'email': 'nguoi$id@example.com', 'isOwner': isOwner};

Map<String, dynamic> householdJson({String name = 'Nhà mình', bool isOwner = true, List<Map<String, dynamic>>? members, List<Map<String, dynamic>>? pending}) => {
  'id': 1,
  'name': name,
  'isOwner': isOwner,
  'warnDays': 3,
  'members': members ?? [member(1, 'Lan', isOwner: true), member(2, 'Minh'), member(3, 'Hoa')],
  'pending': pending ?? [{'id': 9, 'email': 'tuan@example.com'}],
};

final inviteFromMinh = {'id': 5, 'householdName': 'Nhà Minh', 'invitedBy': 'Minh'};

/// Máy chủ giả: [me] là câu trả lời của GET /me, [on] là câu trả lời riêng cho từng đường dẫn.
class FakeServer {
  FakeServer({Map<String, dynamic>? me}) : me = me ?? snapshot(household: householdJson());

  Map<String, dynamic> me;
  bool offline = false;

  /// Giữ câu trả lời lại tới khi xong, để thử lúc máy chủ trả lời chậm.
  Completer<void>? hold;
  final on = <String, FutureOr<http.Response> Function(Map<String, dynamic> body)>{};
  final calls = <String>[];

  /// Phần sau dấu hỏi của lần gọi gần nhất.
  Map<String, String> query = const {};

  /// Trả lời cho những đường dẫn không có trong [on]; null là dùng câu trả lời mặc định.
  http.Response? Function(String key, Map<String, dynamic> body)? fallback;

  late final api = ApiClient(
    client: MockClient((r) async {
      final key = '${r.method} ${r.url.path}';
      calls.add(key);
      query = r.url.queryParameters;
      await hold?.future;
      if (offline) throw const SocketException('tắt');
      final handler = on[key];
      final body = r.body.isEmpty ? <String, dynamic>{} : jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      if (handler != null) return handler(body);
      if (fallback?.call(key, body) case final reply?) return reply;
      if (key == 'GET /me') return jsonResponse({'data': me});
      if (key == 'GET /household/data') return jsonResponse({'data': fridgeJson()});
      return jsonResponse({'data': <String, dynamic>{}});
    }),
  );

  int count(String key) => calls.where((c) => c == key).length;
}

http.Response errorResponse(int status, String code, String message, {String? field}) =>
    jsonResponse({'error': {'code': code, 'message': message, 'field': field}}, status);

class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this.token]);

  String? token;

  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String? value) async => token = value;
}

class MemoryLocalStore implements LocalStore {
  final saved = <String, String>{};

  @override
  Future<String?> read(String name) async => saved[name];
  @override
  Future<void> write(String name, String? text) async => text == null ? saved.remove(name) : saved[name] = text;
}

/// Nạp phông thật; không có bước này chữ trong kiểm thử là các ô vuông, đo tràn chữ sẽ sai.
Future<void> loadFonts() async {
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font in (family['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

void usePhone(WidgetTester tester, {double width = 390, double height = 844, double textScale = 1}) {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = Size(width * 2, height * 2);
  tester.view.padding = const FakeViewPadding(top: 48, bottom: 32); // thanh trạng thái và thanh điều hướng
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

/// Hình SVG giải mã ngoài đồng hồ giả của kiểm thử nên phải chờ bằng thời gian thật.
Future<void> settleImages(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
  }
}

/// Mở app; mặc định là đã đăng nhập và đã ở trong một gia đình.
Future<Session> openApp(WidgetTester tester, {FakeServer? server, bool signedIn = true, TokenStore? store, LocalStore? local, Reminders reminders = const NoReminders(), Push push = const NoPush(), DateTime Function()? now}) async {
  final session = Session((server ?? FakeServer()).api, store ?? MemoryTokenStore(signedIn ? 'the' : null), local ?? MemoryLocalStore());
  await tester.pumpWidget(DiChoApp(session: session, reminders: reminders, push: push, now: now ?? () => kToday));
  await tester.pump();
  await tester.pump();
  await tester.pump();
  return session;
}

/// Phần Android giả của việc nhắc hạn.
class FakeReminders implements Reminders {
  FakeReminders({this.allowed = true, this.canAsk = false, this.offered = false, this.fromNotification = false, this.accept = true});

  bool allowed, canAsk, offered, fromNotification;

  /// Người dùng có đồng ý trong hộp hỏi của Android không.
  bool accept;
  final calls = <String>[];
  final _opened = ValueNotifier(0);

  void tapNotification() {
    fromNotification = true;
    _opened.value++;
  }

  @override
  Listenable get opened => _opened;
  @override
  Future<void> turnOn() async => calls.add('turnOn');
  @override
  Future<void> turnOff() async => calls.add('turnOff');
  @override
  Future<ReminderStatus> status() async => (allowed: allowed, canAsk: canAsk, offered: offered);
  @override
  Future<void> markOffered() async => offered = true;
  @override
  Future<void> enable() async {
    calls.add('enable');
    if (canAsk) allowed = accept;
    canAsk = false;
  }

  @override
  Future<bool> takeOpened() async {
    final was = fromNotification;
    fromNotification = false;
    return was;
  }
}

/// Firebase giả.
class FakePush implements Push {
  /// [tapped]: app đang tắt, được mở bằng cách bấm thông báo. Như Firebase, bật rồi mới biết.
  FakePush({this._tapped});

  int? _tapped, _listId;
  final calls = <String>[];
  final _opened = ValueNotifier(0);
  final _received = StreamController<String>.broadcast();

  void tap(int listId) {
    _listId = listId;
    _opened.value++;
  }

  void receive(String title) => _received.add(title);

  @override
  bool isOn = true;
  @override
  Stream<String> get received => _received.stream;
  @override
  Listenable get opened => _opened;
  @override
  Future<void> turnOn(Future<void> Function(String token) register) async {
    calls.add('turnOn');
    if (_tapped case final id?) {
      _tapped = null;
      tap(id);
    }
    await register('ma-may');
  }

  @override
  Future<void> turnOff() async => calls.add('turnOff');
  @override
  int? takeOpened() {
    final id = _listId;
    _listId = null;
    return id;
  }
}

/// Ô nhập theo nhãn phía trên nó.
Finder field(String label) => find.descendant(of: find.ancestor(of: find.text(label), matching: find.byType(LabeledField)), matching: find.byType(TextField));

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: find.byType(Scaffold), matching: find.text(label)).last);
  await tester.pumpAndSettle();
}

Future<void> showWidgetInApp(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: Scaffold(body: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: child))),
  ),
);

/// Mọi vùng bấm đang hiện phải cao và rộng ít nhất 48.
Future<void> expectTouchTargets(WidgetTester tester) async {
  final handle = tester.ensureSemantics();
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  handle.dispose();
}

Map<String, dynamic> _days(int? cool, int? freezer, int? pantry) => {'cool': cool, 'freezer': freezer, 'pantry': pantry};

/// Danh mục rút gọn, cùng dạng với GET /admin/catalog.
const _nutrition = {
  'Thịt bò thăn': {'kcal': 131, 'protein': 22.1, 'fat': 4.08, 'carb': 0, 'unitGrams': null}, 'Trứng gà': {'kcal': 143, 'protein': 12.6, 'fat': 9.51, 'carb': 0.72, 'unitGrams': 50}, //
  'Hành tây': {'kcal': 40, 'protein': 1.1, 'fat': 0.1, 'carb': 9.34, 'unitGrams': null}, 'Cà chua': {'kcal': 18, 'protein': 0.88, 'fat': 0.2, 'carb': 3.89, 'unitGrams': null},
};

Map<String, dynamic> catalogJson() {
  final units = [
    for (final (i, (name, kind, factor)) in [('g', 'mass', 1), ('kg', 'mass', 1000), ('ml', 'volume', 1), ('lít', 'volume', 1000), ('quả', 'count', null), ('củ', 'count', null), ('bó', 'count', null), ('hộp', 'count', null)].indexed)
      {'id': i + 1, 'name': name, 'kind': kind, 'factor': factor, 'isBase': factor == 1, 'hidden': false, 'inUse': name != 'hộp'},
  ];
  final categories = [
    for (final (i, (name, art, needs, days)) in [
      ('Rau củ', 'carot', true, _days(3, 300, 1)),
      ('Thịt', 'thitbo', true, _days(3, 120, null)),
      ('Cá, hải sản', 'caloc', true, _days(1, 60, null)),
      ('Trứng, sữa, đậu', 'trung', true, _days(5, 30, null)),
      ('Trái cây', 'tao', true, _days(3, 300, 3)),
      ('Gạo, mì, đồ khô', 'gao', true, _days(null, null, 365)),
      ('Gia vị', 'muoi', false, _days(null, null, null)),
    ].indexed)
      {'id': i + 1, 'name': name, 'art': art, 'needsExpiry': needs, 'days': days, 'hidden': false, 'inUse': true},
  ];
  final foods = [
    for (final (i, (name, art, category, unit)) in [
      ('Thịt bò thăn', 'thitbo', 2, 1), ('Thịt ba chỉ', 'bachi', 2, 1), ('Sườn non', 'suon', 2, 1), ('Thịt gà ta', 'ga', 2, 2), //
      ('Tôm sú', 'tom', 3, 1), ('Cá lóc', 'caloc', 3, 1), ('Trứng gà', 'trung', 4, 5), ('Sữa tươi không đường', 'sua', 4, 8), ('Hành tây', 'hanhtay', 1, 6), ('Cà chua', 'cachua', 1, 1),
    ].indexed)
      {'id': i + 1, 'name': name, 'art': art, 'categoryId': category, 'unitId': unit, 'location': 'cool', 'isPrivate': false, 'hidden': name == 'Sườn non', 'inUse': name != 'Cà chua', 'own': null, 'conversions': name == 'Hành tây' ? [{'unitId': 6, 'kind': 'mass', 'factor': 150}] : <Object>[], 'nutrition': _nutrition[name]},
  ];
  return {'units': units, 'categories': categories, 'foods': foods};
}

/// Máy chủ giả có quản trị viên đăng nhập; mọi thay đổi được ghi vào [sent] và danh mục trả về giữ nguyên.
FakeServer adminServer({Map<String, dynamic>? catalog, List<Map<String, dynamic>>? sent}) {
  final server = FakeServer(me: snapshot(isAdmin: true, household: householdJson()));
  final data = catalog ?? catalogJson();
  server.on['GET /admin/catalog'] = (_) => jsonResponse({'data': data});
  server.fallback = (key, body) {
    if (!key.contains('/admin/')) return null;
    sent?.add({'call': key, ...body});
    return jsonResponse({'data': data});
  };
  return server;
}

/// Cuộn tới rồi bấm; danh sách dài chỉ dựng phần đang thấy nên phải cuộn xuống, rồi ngược lên để tìm.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  for (final step in [-150.0, 150.0]) {
    for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
      await tester.drag(find.byWidgetPredicate((w) => w is ListView || w is CustomScrollView).hitTestable().last, Offset(0, step));
      await tester.pumpAndSettle();
    }
  }
  finder = finder.first;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> openCatalog(WidgetTester tester, FakeServer server, [String? tab]) async {
  await openApp(tester, server: server);
  await openTab(tester, 'Gia đình');
  await tapVisible(tester, find.text('Danh mục thực phẩm'));
  if (tab != null) {
    await tester.tap(find.text(tab));
    await tester.pumpAndSettle();
  }
}

/// Một dòng trong tủ. [left] là còn mấy ngày tính từ [kToday], null là không ghi hạn.
Map<String, dynamic> itemJson(int id, int foodId, num quantity, int unitId, {String location = 'cool', int? left, bool estimated = true, int version = 1}) => {
  'id': id, 'foodId': foodId, 'quantity': quantity, 'unitId': unitId, 'location': location, 'storedOn': '2026-12-26', //
  'expiresOn': left == null ? null : formatDay(addDays(kToday, left)), 'estimated': left != null && estimated, 'version': version,
};

Map<String, dynamic> leftoverJson(int id, String name, int servings, {String location = 'cool', int left = 2, int version = 1}) => {
  'id': id, 'name': name, 'servings': servings, 'location': location, 'storedOn': '2026-12-26', 'expiresOn': formatDay(addDays(kToday, left)), 'estimated': true, 'version': version, //
};

/// Cùng dạng với GET /household/data. Mặc định là nhà mới: tủ trống, chưa có danh sách.
Map<String, dynamic> fridgeJson({List<Map<String, dynamic>> items = const [], List<Map<String, dynamic>> usual = const [], List<Map<String, dynamic>> lists = const [], List<Map<String, dynamic>> recipes = const [], List<Map<String, dynamic>> meals = const [], List<Map<String, dynamic>> library = const [], List<int> favourites = const [], List<Map<String, dynamic>> leftovers = const [], List<Map<String, dynamic>> suggestions = const [], Map<String, dynamic>? catalog, Eating eating = const (eaters: [], conflicts: [], ai: false), bool isOwner = true, String rev = 'so-1'}) => {
  'catalog': catalog ?? catalogJson(),
  'items': items,
  'leftovers': leftovers,
  'usual': usual,
  'common': [7, 1, 10, 8, 2],
  'lists': lists,
  'recipes': recipes,
  'library': library,
  'favourites': favourites,
  'suggestions': suggestions,
  'meals': meals,
  'eating': eating.eaters.isEmpty ? [eaterJson(1, 'Lan'), eaterJson(2, 'Minh'), eaterJson(3, 'Hoa')] : eating.eaters,
  'conflicts': eating.conflicts,
  'ai': eating.ai,
  'aiName': 'Gemini (Google)',
  'me': {'id': 1, 'isOwner': isOwner},
  'rev': rev,
};

/// Ăn uống của cả nhà, công thức có người không ăn được, và máy chủ có bật AI không.
typedef Eating = ({List<Map<String, dynamic>> eaters, List<Map<String, dynamic>> conflicts, bool ai});

Map<String, dynamic> eaterJson(int id, String name, {List<String> allergies = const [], String? diet, List<int> avoid = const [], String taste = ''}) => {'userId': id, 'name': name, 'allergies': allergies, 'diet': diet, 'avoid': avoid, 'taste': taste};
Map<String, dynamic> conflictJson(int recipeId, int userId, String kind, Object what) => {'recipeId': recipeId, 'userId': userId, 'kind': kind, 'what': what};

/// Tủ có đủ bốn nhóm.
List<Map<String, dynamic>> fullFridge() => [
  itemJson(1, 6, 1200, 1, left: 9, location: 'freezer', estimated: false),
  itemJson(2, 8, 2, 8, left: 0, estimated: false),
  itemJson(3, 1, 200, 1, left: 2),
  itemJson(4, 7, 6, 5, left: 4),
  itemJson(5, 2, 300, 1, left: -1),
  itemJson(6, 4, 1.5, 2, left: 3, location: 'freezer'),
  itemJson(7, 9, 3, 6, location: 'pantry'),
];

/// Máy chủ giả có tủ [fridge]; mọi thay đổi được ghi vào [sent].
FakeServer fridgeServer({Map<String, dynamic>? fridge, List<Map<String, dynamic>>? sent, Map<String, dynamic>? household}) {
  final server = FakeServer(me: snapshot(household: household ?? householdJson()));
  final data = fridge ?? fridgeJson(items: fullFridge());
  server.on['GET /household/data'] = (_) => jsonResponse({'data': data});
  server.fallback = (key, body) {
    if (!key.contains('/household/fridge')) return null;
    sent?.add({'call': key, ...body});
    return jsonResponse({'data': {...data, if (key.endsWith('/out')) 'undoId': 77}});
  };
  return server;
}

Future<void> openFridge(WidgetTester tester, FakeServer server) async {
  await openApp(tester, server: server);
  await openTab(tester, 'Tủ lạnh');
}
