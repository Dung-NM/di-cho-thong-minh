import 'dart:math';

import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'catalog.dart';
import 'dates.dart';
import 'models.dart';

/// Còn hạn hay không (BR-04). Thứ tự ở đây là thứ tự các nhóm trong tủ.
enum Freshness {
  expired('Quá hạn'),
  expiring('Sắp hết hạn'),
  fresh('Còn hạn'),
  none('Không ghi hạn');

  const Freshness(this.label);

  final String label;

  static Freshness of(DateTime? expiresOn, DateTime today, int warnDays) {
    if (expiresOn == null) return none;
    final left = daysBetween(today, expiresOn);
    return left < 0
        ? expired
        : left <= warnDays
        ? expiring
        : fresh;
  }
}

/// "Còn 2 ngày", "Hết hạn hôm nay", "Quá hạn 1 ngày", xa hơn hai tuần thì ghi ngày.
String expiryText(DateTime expiresOn, DateTime today) => switch (daysBetween(today, expiresOn)) {
  < 0 && final n => 'Quá hạn ${-n} ngày',
  0 => 'Hết hạn hôm nay',
  <= 14 && final n => 'Còn $n ngày',
  _ => 'Hạn ${dateNear(expiresOn, today)}',
};

/// Hạn gợi ý = ngày cất + số ngày để được ở nơi đó (BR-09). Null là không có gì để gợi ý.
DateTime? estimateExpiry(ShelfLife life, Place place, DateTime storedOn) {
  final days = life.needsExpiry ? life.days[place] : null;
  return days == null ? null : addDays(storedOn, days);
}

class FridgeItem {
  FridgeItem.fromJson(Json j)
    : id = j['id'] as int,
      foodId = j['foodId'] as int,
      quantity = (j['quantity'] as num).toDouble(),
      unitId = j['unitId'] as int,
      place = Place.values.byName(j['location'] as String),
      storedOn = parseDay(j['storedOn'] as String),
      expiresOn = j['expiresOn'] == null ? null : parseDay(j['expiresOn'] as String),
      estimated = j['estimated'] as bool,
      version = j['version'] as int;

  final int id;
  final int foodId;
  final double quantity;
  final int unitId;
  final Place place;

  /// Ngày cất vào nơi đang để.
  final DateTime storedOn;
  final DateTime? expiresOn;

  /// Hạn do app gợi ý, không phải người dùng nhập.
  final bool estimated;
  final int version;
}

/// Một lượng món để cất: bao nhiêu, đơn vị nào, để đâu.
typedef Portion = ({double quantity, int unitId, Place place});

/// Nấc cộng trừ và lượng điền sẵn theo đơn vị: 500 g, 1 kg, 1 quả.
extension UnitSteps on Unit {
  bool get _small => factor != null && factor! < 10;

  double get step => _small
      ? 50
      : (factor ?? 0) >= 1000
      ? 0.5
      : 1;
  double get firstAmount => _small ? 500 : 1;

  double up(double q) => _tidy(((q / step + 1e-9).floor() + 1) * step);

  /// Null khi không bớt được nữa.
  double? down(double q) {
    final n = _tidy(((q / step - 1e-9).ceil() - 1) * step);
    return n > 0 ? n : null;
  }
}

double _tidy(double n) => (n * 1000).round() / 1000;

/// Đổi số lượng của một món sang đơn vị khác. Null khi không quy đổi được (BR-02).
double? convertAmount(Food food, double quantity, Unit from, Unit to) {
  if (from.id == to.id) return quantity;
  ({UnitKind kind, double factor})? base(Unit u) => u.kind == UnitKind.count ? food.conversions[u.id] : (kind: u.kind, factor: u.factor!);
  final (a, b) = (base(from), base(to));
  if (a == null || b == null || a.kind != b.kind) return null;
  final n = _tidy(quantity * a.factor / b.factor);
  return n > 0 ? n : null;
}

/// Tủ lạnh và danh mục của nhà, lấy cùng một lần.
class Fridge {
  Fridge.fromJson(Json j)
    : catalog = Catalog.fromJson(j['catalog'] as Json),
      items = [for (final x in (j['items'] as List).cast<Json>()) FridgeItem.fromJson(x)],
      last = {
        for (final x in (j['usual'] as List).cast<Json>())
          x['foodId'] as int: (quantity: (x['quantity'] as num).toDouble(), unitId: x['unitId'] as int, place: Place.values.byName(x['location'] as String)),
      },
      _common = (j['common'] as List).cast<int>();

  final Catalog catalog;
  final List<FridgeItem> items;

  /// Lần cất gần nhất của từng món, món hay cất đứng trước.
  final Map<int, Portion> last;
  final List<int> _common;

  FridgeItem? itemOf(int id) => items.where((i) => i.id == id).firstOrNull;
  Unit unitOf(FridgeItem i) => catalog.unitOf(i.unitId);

  /// Món nhà hay cất; chưa đủ 12 thì thêm các món thông dụng.
  List<Food> get usual {
    final open = {for (final f in catalog.foods) if (!f.hidden) f.id: f};
    final mine = [for (final id in last.keys) ?open[id]].take(20).toList();
    final more = [for (final id in _common) if (!last.containsKey(id)) ?open[id]].take(max(0, 12 - mine.length));
    return [...mine, ...more];
  }

  /// Lượng điền sẵn: theo lần trước, chưa có thì theo đơn vị hay dùng của món (FR-20).
  Portion startOf(Food f) {
    final before = last[f.id];
    if (before != null && (before.unitId == f.unitId || !catalog.unitOf(before.unitId).hidden)) return before;
    return (quantity: catalog.unitOf(f.unitId).firstAmount, unitId: f.unitId, place: before?.place ?? f.place);
  }
}

/// Điều kiện tìm và lọc (FR-08).
@immutable
class FridgeFilter {
  const FridgeFilter({this.text = '', this.place, this.freshness, this.categories = const {}});

  final String text;

  /// Null là tất cả.
  final Place? place;
  final Freshness? freshness;

  /// Rỗng là mọi loại.
  final Set<int> categories;

  /// Có đang lọc bằng bảng lọc không, để nút Lọc đổi màu.
  bool get sheetActive => freshness != null || categories.isNotEmpty;

  FridgeFilter withText(String v) => FridgeFilter(text: v, place: place, freshness: freshness, categories: categories);
  FridgeFilter withPlace(Place? v) => FridgeFilter(text: text, place: v, freshness: freshness, categories: categories);
  FridgeFilter withFreshness(Freshness? v) => FridgeFilter(text: text, place: place, freshness: v, categories: categories);
  FridgeFilter toggle(int category) =>
      FridgeFilter(text: text, place: place, freshness: freshness, categories: categories.contains(category) ? ({...categories}..remove(category)) : {...categories, category});

  /// Món khớp điều kiện, chia nhóm theo hạn, hết hạn trước đứng trước. Nhóm trống thì không có.
  Map<Freshness, List<FridgeItem>> apply(Fridge fridge, DateTime today, int warnDays) {
    final foods = {for (final f in fridge.catalog.search(text)) if (categories.isEmpty || categories.contains(f.categoryId)) f.id: f};
    final groups = <Freshness, List<FridgeItem>>{};
    for (final i in fridge.items) {
      final group = Freshness.of(i.expiresOn, today, warnDays);
      if (!foods.containsKey(i.foodId) || (place != null && i.place != place) || (freshness != null && group != freshness)) continue;
      (groups[group] ??= []).add(i);
    }
    for (final g in groups.values) {
      g.sort((a, b) {
        final byDay = a.expiresOn == null || b.expiresOn == null ? 0 : a.expiresOn!.compareTo(b.expiresOn!);
        return byDay != 0 ? byDay : a.id - b.id;
      });
    }
    return {for (final k in Freshness.values) k: ?groups[k]};
  }
}

enum TakeOutReason { used, discarded }

/// Tủ lạnh đang hiện trên máy. Mỗi thay đổi xong, máy chủ gửi lại cả tủ.
class FridgeStore extends ChangeNotifier {
  FridgeStore(this._api, {this.onLeftHousehold});

  final ApiClient _api;

  /// Gọi khi máy chủ nói người này không còn trong gia đình.
  final VoidCallback? onLeftHousehold;

  Fridge? fridge;

  /// Lần làm mới gần nhất không tới được máy chủ; [fridge] là đồ tải từ trước.
  String? error;

  /// [_epoch] tăng khi một thay đổi được gửi đi và khi nó xong.
  int _changes = 0, _reads = 0, _epoch = 0;
  bool _closed = false;

  Future<void> load() async {
    final (epoch, turn) = (_epoch, ++_reads);
    // Có thay đổi gửi đi trong lúc chờ thì câu trả lời này có thể đã cũ.
    bool outdated() => _closed || epoch != _epoch || turn != _reads;
    try {
      final data = await _api.get('/household/fridge');
      if (!outdated()) _take(data);
    } on ApiException catch (e) {
      if (outdated()) return;
      _checkHousehold(e);
      error = e.message;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> loadQuietly() => load().onError<ApiException>((_, _) {});

  /// [requestId] giữ nguyên khi gửi lại, để mạng chập chờn không thành cất hai lần.
  Future<void> store(Map<int, Portion> picks, String requestId) => _change(
    () => _api.post('/household/fridge', {
      'requestId': requestId,
      'items': [
        for (final MapEntry(:key, :value) in picks.entries) {'foodId': key, 'quantity': value.quantity, 'unitId': value.unitId, 'location': value.place.name},
      ],
    }),
  );

  Future<void> update(FridgeItem item, Portion portion, {required DateTime? expiresOn, required bool estimated}) => _change(
    () => _api.put('/household/fridge/${item.id}', {
      'version': item.version,
      'quantity': portion.quantity,
      'unitId': portion.unitId,
      'location': portion.place.name,
      'expiresOn': expiresOn == null ? null : formatDay(expiresOn),
      'estimated': estimated,
    }),
  );

  /// Trả về mã để hoàn tác.
  Future<int> takeOut(FridgeItem item, TakeOutReason reason) async =>
      (await _change(() => _api.post('/household/fridge/${item.id}/out', {'reason': reason.name, 'version': item.version})))['undoId'] as int;

  Future<void> undo(int undoId) => _change(() => _api.post('/household/fridge/undo/$undoId'));

  /// BR-14: món riêng của nhà. Trùng tên với món đã có thì máy chủ trả về món đó.
  Future<({Food food, bool existed})> addFood(String name, int categoryId, int unitId) async {
    final data = (await _api.post('/household/foods', {'name': name, 'categoryId': categoryId, 'unitId': unitId}))! as Json;
    final food = Food.fromJson(data['food'] as Json);
    final foods = fridge!.catalog.foods;
    if (!foods.any((f) => f.id == food.id)) foods.add(food);
    if (!_closed) notifyListeners();
    return (food: food, existed: data['existed'] as bool);
  }

  Future<Json> _change(Future<Object?> Function() send) async {
    final turn = ++_changes;
    _epoch++;
    try {
      final data = (await send().whenComplete(() => _epoch++))! as Json;
      if (turn == _changes) _take(data);
      return data;
    } on ApiException catch (e) {
      _checkHousehold(e);
      // Bị từ chối thường vì người khác vừa đổi: lấy lại để thấy số mới.
      if (!e.offline && e.field == null) await loadQuietly();
      rethrow;
    }
  }

  void _checkHousehold(ApiException e) {
    if (e.code == 'no_household') onLeftHousehold?.call();
  }

  void _take(Object? data) {
    if (_closed) return;
    fridge = Fridge.fromJson(data! as Json);
    error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}

/// Mã ngẫu nhiên cho một lần gửi.
String newRequestId() {
  final random = Random.secure();
  return [for (var i = 0; i < 24; i++) random.nextInt(16).toRadixString(16)].join();
}
