import 'models.dart';

DateTime _time(Object? text) => DateTime.parse(text! as String).toLocal();

/// "3/12/2026".
String fullDate(DateTime t) => '${t.day}/${t.month}/${t.year}';

/// "8:05 27/12".
String clockDate(DateTime t) => '${t.hour}:${'${t.minute}'.padLeft(2, '0')} ${t.day}/${t.month}';

/// Một tài khoản trong màn quản trị.
class Account {
  Account.fromJson(Json j)
    : id = j['id'] as int,
      name = j['name'] as String,
      email = j['email'] as String,
      isAdmin = j['isAdmin'] as bool,
      verified = j['verified'] as bool,
      locked = j['locked'] as bool,
      createdAt = _time(j['createdAt']),
      household = j['household'] as String?,
      isOwner = j['isOwner'] as bool,
      householdSize = j['householdSize'] as int;

  final int id;
  final String name, email;
  final bool isAdmin, verified, locked;
  final DateTime createdAt;

  /// Tên nhà đang ở, null là chưa vào nhà nào.
  final String? household;
  final bool isOwner;
  final int householdSize;

  String get home => household == null ? 'Chưa vào gia đình nào' : [household!, if (isOwner) 'chủ hộ', '$householdSize người'].join(' · ');
}

enum AccountFilter {
  all('Tất cả'),
  locked('Đang khóa'),
  unverified('Chưa xác minh');

  const AccountFilter(this.label);

  final String label;
}

/// [name] của ba giá trị này là giá trị máy chủ dùng, riêng `new` trùng từ khóa của Dart.
enum ReviewState {
  waiting('new', 'Chờ duyệt'),
  ok('ok', 'Đã duyệt'),
  hidden('hidden', 'Đang ẩn');

  const ReviewState(this.code, this.label);

  final String code, label;
}

/// Thực phẩm riêng hoặc công thức do người dùng nhập. Không kèm tên nhà hay tên người nhập.
class ReviewItem {
  ReviewItem.fromJson(Json j)
    : type = j['type'] as String,
      id = j['id'] as int,
      name = j['name'] as String,
      state = ReviewState.values.firstWhere((s) => s.code == j['state']),
      createdAt = _time(j['createdAt']),
      note = j['note'] as String?,
      version = j['version'] as int?,
      categoryId = j['categoryId'] as int?,
      category = j['category'] as String?,
      unit = j['unit'] as String?,
      servings = j['servings'] as int?,
      steps = (j['steps'] as String? ?? '').split('\n').where((s) => s.isNotEmpty).toList(),
      doubts = (j['doubts'] as List? ?? const []).cast<String>(),
      ingredients = [for (final i in (j['ingredients'] as List? ?? const []).cast<Json>()) (name: i['name'] as String, quantity: i['quantity'] as num, unit: i['unit'] as String)];

  final String type;
  final int id;
  final String name;
  final ReviewState state;
  final DateTime createdAt;

  /// Lý do đang ẩn.
  final String? note;

  // Của thực phẩm.
  final int? categoryId;
  final String? category, unit;

  // Của công thức.
  final int? version, servings;
  final List<String> steps;
  final List<({String name, num quantity, String unit})> ingredients;

  /// Những chỗ đáng ngờ máy chủ thấy.
  final List<String> doubts;

  bool get isRecipe => type == 'recipe';
  String get about => isRecipe ? 'Công thức · $servings người · ${ingredients.length} nguyên liệu' : 'Thực phẩm · $category · $unit';
}

/// Một đường dẫn của máy chủ. Thời gian tính bằng mili giây.
typedef RouteTime = ({String route, int count, int failed, double average, double p95, double max});

typedef ServerFault = ({DateTime at, String route, String kind, String? where});

class Health {
  Health.fromJson(Json j)
    : startedAt = _time(j['startedAt']),
      count = j['count'] as int,
      failed = j['failed'] as int,
      average = _ms(j['average']),
      p95 = _ms(j['p95']),
      database = _ms(j['database']),
      memory = j['memory'] as int,
      totals = (j['totals'] as Json).cast<String, int>(),
      routes = [
        for (final r in (j['routes'] as List).cast<Json>())
          (route: r['route'] as String, count: r['count'] as int, failed: r['failed'] as int, average: _ms(r['average']), p95: _ms(r['p95']), max: _ms(r['max'])),
      ],
      errors = [for (final e in (j['errors'] as List).cast<Json>()) (at: _time(e['at']), route: e['route'] as String, kind: e['kind'] as String, where: e['where'] as String?)];

  final DateTime startedAt;
  final int count, failed, memory;
  final double average, p95, database;

  /// users, households, lists, items, bytes.
  final Map<String, int> totals;

  /// Tốn nhiều thời gian nhất đứng đầu.
  final List<RouteTime> routes;
  final List<ServerFault> errors;

  static double _ms(Object? v) => (v! as num).toDouble();
}
