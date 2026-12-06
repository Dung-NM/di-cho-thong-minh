import 'catalog.dart';
import 'dates.dart';
import 'models.dart';
import 'text.dart';

enum StatsBy {
  week('Tuần'),
  month('Tháng');

  const StatsBy(this.label);

  final String label;
}

typedef Amount = ({double quantity, int unitId});

/// Một thực phẩm trong một kỳ: mua, dùng hay bỏ [times] lần, cộng lại là [amounts].
class FoodCount {
  FoodCount.fromJson(Json j)
    : foodId = j['foodId'] as int,
      times = j['times'] as int,
      spent = (j['spent'] as num? ?? 0).toInt(),
      expired = j['expired'] == true,
      amounts = [for (final a in (j['amounts'] as List).cast<Json>()) (quantity: (a['quantity'] as num).toDouble(), unitId: a['unitId'] as int)];

  final int foodId, times, spent;
  final bool expired;
  final List<Amount> amounts;

  /// "1,2 kg", "500 g và 2 quả" khi hai đơn vị không cộng được với nhau.
  String amountText(Catalog c) => [for (final a in amounts) '${formatNumber(a.quantity)} ${c.unitOf(a.unitId).name}'].join(' và ');
}

typedef WastedDish = ({String name, int servings, bool expired});

/// Một tuần hoặc một tháng.
class Period {
  Period.fromJson(Json j)
    : from = parseDay(j['from'] as String),
      to = parseDay(j['to'] as String),
      spent = (j['spent'] as num).toInt(),
      unpriced = j['unpriced'] as int,
      bought = _foods(j['bought']),
      used = _foods(j['used']),
      wasted = _foods(j['wasted']),
      wastedDishes = [for (final d in (j['wastedDishes'] as List).cast<Json>()) (name: d['name'] as String, servings: d['servings'] as int, expired: d['expired'] as bool)];

  static List<FoodCount> _foods(Object? list) => [for (final f in (list! as List).cast<Json>()) FoodCount.fromJson(f)];

  final DateTime from, to;
  final int spent;

  /// Số món đã mua mà không ghi giá, nên chưa có trong [spent].
  final int unpriced;
  final List<FoodCount> bought, used, wasted;
  final List<WastedDish> wastedDishes;

  int get expiredCount => wasted.where((w) => w.expired).length + wastedDishes.where((w) => w.expired).length;
  int get otherWasteCount => wasted.length + wastedDishes.length - expiredCount;
  bool get isEmpty => bought.isEmpty && used.isEmpty && wasted.isEmpty && wastedDishes.isEmpty;

  /// Số lần lấy ra dùng, theo mã loại thực phẩm.
  int usedIn(int categoryId, Catalog c) => [for (final u in used) if (c.foodOf(u.foodId).categoryId == categoryId) u.times].fold(0, (a, b) => a + b);
}

class Stats {
  Stats.fromJson(Json j, this.by) : catalog = Catalog.fromJson(j['catalog'] as Json), periods = [for (final p in (j['periods'] as List).cast<Json>()) Period.fromJson(p)];

  final StatsBy by;

  /// Chỉ có những món nhắc tới trong [periods], kể cả món nay đã ẩn khỏi danh mục.
  final Catalog catalog;

  /// Cũ trước mới sau; kỳ đầu chỉ để so sánh, kỳ cuối là kỳ này.
  final List<Period> periods;

  bool get isEmpty => periods.every((p) => p.isEmpty);

  /// Nhãn dưới cột: "21/12" là tuần bắt đầu ngày 21/12, "Th 12" là tháng 12.
  String shortName(int i) => by == StatsBy.week ? shortDate(periods[i].from) : 'Th ${periods[i].from.month}';

  /// "tuần này", "tuần 14/12", "tháng 11".
  String name(int i) => i == periods.length - 1
      ? (by == StatsBy.week ? 'tuần này' : 'tháng này')
      : by == StatsBy.week
      ? 'tuần ${shortDate(periods[i].from)}'
      : 'tháng ${periods[i].from.month}';

  /// Các loại đã dùng trong kỳ [i], dùng nhiều đứng trước.
  List<Category> categoriesUsed(int i) {
    final p = periods[i];
    return [for (final c in catalog.categories) if (p.usedIn(c.id, catalog) > 0) c]..sort((a, b) => p.usedIn(b.id, catalog).compareTo(p.usedIn(a.id, catalog)));
  }
}

String moneyText(int dong) => '${formatNumber(dong)} đ';

/// Gọn để đặt trên đầu cột: 850 nghìn là "850k", 1.240.000 là "1,2tr".
String shortMoney(int dong) => dong < 1000
    ? formatNumber(dong)
    : dong < 999500
    ? '${(dong / 1000).round()}k'
    : '${formatNumber((dong / 100000).round() / 10)}tr';
