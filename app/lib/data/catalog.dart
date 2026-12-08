import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'models.dart';
import 'nutrition.dart';
import 'text.dart';

/// Nơi cất đồ. [name] là giá trị máy chủ dùng.
enum Place {
  cool('Ngăn mát', 'Mát'),
  freezer('Ngăn đá', 'Đá'),
  pantry('Kệ bếp', 'Kệ');

  const Place(this.label, this.short);

  final String label;
  final String short;
}

enum UnitKind {
  count('Đếm'),
  mass('Khối lượng'),
  volume('Thể tích');

  const UnitKind(this.label);

  final String label;

  /// Đơn vị gốc của phép quy đổi.
  String get base => this == volume ? 'ml' : 'g';
}

/// Để được bao lâu ở từng nơi. Nơi không có số nghĩa là app không gợi ý hạn (BR-09, BR-10).
@immutable
class ShelfLife {
  const ShelfLife({this.needsExpiry = true, this.days = const {}});

  ShelfLife.fromJson(Json j)
    : needsExpiry = j['needsExpiry'] as bool,
      days = {
        for (final p in Place.values)
          if ((j['days'] as Json)[p.name] case final int n) p: n,
      };

  final bool needsExpiry;
  final Map<Place, int> days;

  ShelfLife withDays(Place place, int? n) => ShelfLife(needsExpiry: needsExpiry, days: {...days, place: ?n}..removeWhere((p, _) => p == place && n == null));

  Json toJson() => {
    'needsExpiry': needsExpiry,
    'days': {for (final p in Place.values) p.name: days[p]},
  };

  /// "ngăn mát 3 ngày, ngăn đá 300 ngày".
  String describe() => _empty?.toLowerCase() ?? [for (final p in Place.values) if (days[p] case final n?) '${p.label.toLowerCase()} $n ngày'].join(', ');

  /// "Mát 3 · Đá 300 ngày", gọn cho vừa một dòng trong danh sách.
  String get summary => _empty ?? '${[for (final p in Place.values) if (days[p] case final n?) '${p.short} $n'].join(' · ')} ngày';

  String? get _empty => !needsExpiry
      ? 'Không cần hạn'
      : days.isEmpty
      ? 'Chưa có gợi ý hạn'
      : null;
}

/// Phần chung của món, loại và đơn vị trong màn quản trị.
sealed class CatalogEntry {
  CatalogEntry(Json j) : id = j['id'] as int, name = j['name'] as String, hidden = j['hidden'] as bool, tip = j['tip'] as String?, inUse = j['inUse'] as bool? ?? true;

  final int id;
  final String name;
  final bool hidden;

  /// Cách bảo quản. Đơn vị không có; món để trống thì theo loại.
  final String? tip;

  /// Đang được dùng ở đâu đó: chỉ ẩn được, không xóa được (BR-08).
  final bool inUse;

  /// Đoạn đường dẫn trên máy chủ.
  String get path;
}

class Unit extends CatalogEntry {
  Unit.fromJson(super.j)
    : kind = UnitKind.values.byName(j['kind'] as String),
      factor = (j['factor'] as num?)?.toDouble(),
      isBase = j['isBase'] as bool;

  final UnitKind kind;
  final double? factor;

  /// g và ml: gốc của mọi phép quy đổi, không sửa được.
  final bool isBase;

  @override
  String get path => 'units';

  String get rule => isBase
      ? 'Đơn vị gốc'
      : kind == UnitKind.count
      ? 'Tùy thực phẩm'
      : '1 $name = ${formatNumber(factor!)} ${kind.base}';
}

class Category extends CatalogEntry {
  Category.fromJson(super.j) : art = j['art'] as String?, shelfLife = ShelfLife.fromJson(j);

  final String? art;
  final ShelfLife shelfLife;

  @override
  String get path => 'categories';
}

/// Quy đổi riêng của một món cho đơn vị đếm: 1 củ hành tây = 150 g.
typedef Conversion = ({UnitKind kind, double factor});

class Food extends CatalogEntry {
  Food.fromJson(super.j)
    : art = j['art'] as String?,
      categoryId = j['categoryId'] as int,
      unitId = j['unitId'] as int,
      place = Place.values.byName(j['location'] as String),
      isPrivate = j['isPrivate'] as bool,
      own = j['own'] == null ? null : ShelfLife.fromJson(j['own'] as Json),
      nutrition = j['nutrition'] == null ? null : Nutrition.fromJson(j['nutrition'] as Json),
      conversions = {
        for (final c in (j['conversions'] as List).cast<Json>())
          c['unitId'] as int: (kind: UnitKind.values.byName(c['kind'] as String), factor: (c['factor'] as num).toDouble()),
      };

  final String? art;
  final int categoryId;
  final int unitId;

  /// Nơi hay cất.
  final Place place;

  /// Món riêng của nhà, nhà khác không thấy (BR-14).
  final bool isPrivate;

  /// Số ngày bảo quản riêng, null là theo loại.
  final ShelfLife? own;

  /// Null là chưa có số liệu, ví dụ món riêng của nhà.
  final Nutrition? nutrition;

  /// Theo mã đơn vị.
  final Map<int, Conversion> conversions;

  @override
  String get path => 'foods';
}

class Catalog {
  Catalog.fromJson(Json j)
    : units = [for (final x in (j['units'] as List).cast<Json>()) Unit.fromJson(x)],
      categories = [for (final x in (j['categories'] as List).cast<Json>()) Category.fromJson(x)],
      foods = [for (final x in (j['foods'] as List).cast<Json>()) Food.fromJson(x)];

  final List<Unit> units;
  final List<Category> categories;
  final List<Food> foods;

  Unit unitOf(int id) => units.firstWhere((u) => u.id == id);
  Category categoryOf(int id) => categories.firstWhere((c) => c.id == id);

  /// Số ngày bảo quản đang áp dụng cho món: đặt riêng, không thì theo loại.
  ShelfLife shelfLifeOf(Food f) => f.own ?? categoryOf(f.categoryId).shelfLife;

  /// Nên cất thế nào: câu của món, không có thì của loại, rồi tới nơi để được lâu nhất. Null khi không có gì để nói.
  String? storageAdvice(Food f) {
    final life = shelfLifeOf(f), days = life.needsExpiry ? life.days : const <Place, int>{};
    final best = days.length < 2 ? null : days.entries.reduce((a, b) => b.value > a.value ? b : a);
    final parts = [?f.tip ?? categoryOf(f.categoryId).tip, if (best != null) 'Để được lâu nhất ở ${best.key.label.toLowerCase()}, khoảng ${best.value} ngày.'];
    return parts.isEmpty ? null : parts.join(' ');
  }

  /// Món không cần theo dõi hạn thì coi là gia vị, nhà nào cũng sẵn (BR-10).
  bool isSpice(Food f) => !shelfLifeOf(f).needsExpiry;

  Food foodOf(int id) => foods.firstWhere((f) => f.id == id);

  List<Food> search(String text) {
    final q = plain(text);
    return q.isEmpty ? foods : [for (final f in foods) if (plain(f.name).contains(q)) f];
  }
}

/// Danh mục chung khi quản trị viên đang sửa. Mỗi thay đổi xong, máy chủ gửi lại cả danh mục nên màn hình luôn khớp.
class CatalogAdmin extends ChangeNotifier {
  CatalogAdmin(this._api);

  final ApiClient _api;
  Catalog? catalog;
  bool _closed = false;

  Future<void> load() => _take(_api.get('/admin/catalog'));

  /// [id] null là thêm mới. [path] là foods, categories hoặc units.
  Future<void> save(String path, int? id, Json body) => _change(id == null ? _api.post('/admin/$path', body) : _api.put('/admin/$path/$id', body));
  Future<void> setHidden(CatalogEntry e, bool hidden) => _change(_api.put('/admin/${e.path}/${e.id}/hidden', {'hidden': hidden}));
  Future<void> remove(CatalogEntry e) => _change(_api.delete('/admin/${e.path}/${e.id}'));

  Future<void> _change(Future<Object?> reply) async {
    try {
      await _take(reply);
    } on ApiException catch (e) {
      // Bị từ chối thường vì danh mục vừa đổi ở chỗ khác: lấy lại để lần mở sau đúng với hiện tại.
      if (!e.offline && e.field == null) await load().onError<ApiException>((_, _) {});
      rethrow;
    }
  }

  Future<void> _take(Future<Object?> reply) async {
    catalog = Catalog.fromJson((await reply)! as Json);
    if (!_closed) notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
