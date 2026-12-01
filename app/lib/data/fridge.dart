import 'dart:math';

import 'package:flutter/foundation.dart';

import 'catalog.dart';
import 'dates.dart';
import 'models.dart';
import 'text.dart';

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

/// Món đã nấu để được mấy ngày, giống LEFTOVER_DAYS ở backend/src/rules/cooking.js.
const kLeftoverLife = ShelfLife(days: {Place.cool: 3, Place.freezer: 60});

/// Món đã nấu còn thừa, tính theo phần ăn (FR-25). Không phải nguyên liệu (BR-12).
class Leftover {
  Leftover.fromJson(Json j)
    : id = j['id'] as int,
      name = j['name'] as String,
      servings = j['servings'] as int,
      place = Place.values.byName(j['location'] as String),
      storedOn = parseDay(j['storedOn'] as String),
      expiresOn = parseDay(j['expiresOn'] as String),
      estimated = j['estimated'] as bool,
      version = j['version'] as int;

  final int id;
  final String name;
  final int servings;
  final Place place;
  final DateTime storedOn, expiresOn;
  final bool estimated;
  final int version;
}

/// Phần thừa muốn cất: mấy phần, ở đâu, dùng tới ngày nào.
typedef LeftoverDraft = ({int servings, Place place, DateTime expiresOn, bool estimated});

extension LeftoverDraftJson on LeftoverDraft {
  Json toJson() => {'servings': servings, 'location': place.name, 'expiresOn': formatDay(expiresOn), 'estimated': estimated};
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

/// Tủ lạnh và danh mục của nhà.
class Fridge {
  Fridge.fromJson(Json j)
    : catalog = Catalog.fromJson(j['catalog'] as Json),
      items = [for (final x in (j['items'] as List).cast<Json>()) FridgeItem.fromJson(x)],
      leftovers = [for (final x in (j['leftovers'] as List? ?? const []).cast<Json>()) Leftover.fromJson(x)],
      last = {
        for (final x in (j['usual'] as List).cast<Json>())
          x['foodId'] as int: (quantity: (x['quantity'] as num).toDouble(), unitId: x['unitId'] as int, place: Place.values.byName(x['location'] as String)),
      },
      _common = (j['common'] as List).cast<int>();

  final Catalog catalog;
  final List<FridgeItem> items;

  /// Món đã nấu còn thừa, hết hạn trước đứng trước.
  final List<Leftover> leftovers;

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

  /// Nhà còn bao nhiêu món này, không tính đồ quá hạn. Các lượng quy đổi được thì cộng lại (BR-02).
  List<({double quantity, Unit unit})> stockOf(Food food, DateTime today) {
    final out = <({double quantity, Unit unit})>[];
    for (final i in items) {
      if (i.foodId != food.id || Freshness.of(i.expiresOn, today, 0) == Freshness.expired) continue;
      // Ưu tiên đơn vị hay dùng của món: 200 g với 1 kg thịt thành 1.200 g.
      final usual = catalog.unitOf(food.unitId), own = unitOf(i);
      final inUsual = convertAmount(food, i.quantity, own, usual);
      final (quantity, unit) = inUsual == null ? (i.quantity, own) : (inUsual, usual);
      final at = out.indexWhere((x) => convertAmount(food, quantity, unit, x.unit) != null);
      at < 0 ? out.add((quantity: quantity, unit: unit)) : out[at] = (quantity: _tidy(out[at].quantity + convertAmount(food, quantity, unit, out[at].unit)!), unit: out[at].unit);
    }
    return out;
  }

  /// "Nhà còn 200 g". Null là nhà không còn.
  String? stockText(Food food, DateTime today) {
    final stock = stockOf(food, today);
    return stock.isEmpty ? null : 'Nhà còn ${[for (final s in stock) '${formatNumber(s.quantity)} ${s.unit.name}'].join(', ')}';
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

/// Món đã nấu khớp điều kiện; đang chọn loại thực phẩm thì không có, vì món đã nấu không thuộc loại nào.
extension LeftoverFilter on FridgeFilter {
  List<Leftover> cooked(Fridge fridge, DateTime today, int warnDays) => [
    for (final l in fridge.leftovers)
      if (categories.isEmpty && plain(l.name).contains(plain(text)) && (place == null || l.place == place) && (freshness == null || Freshness.of(l.expiresOn, today, warnDays) == freshness)) l,
  ];
}

enum TakeOutReason { used, discarded }
