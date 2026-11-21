import 'dates.dart';
import 'fridge.dart';
import 'models.dart';
import 'text.dart';

/// Một dòng tính được từ kế hoạch: một thực phẩm theo một đơn vị (FR-12).
class Need {
  Need.fromJson(Json j)
    : foodId = j['foodId'] as int,
      unitId = j['unitId'] as int,
      need = _number(j['need']),
      have = _number(j['have']),
      buy = _number(j['buy']),
      full = _number(j['full']),
      stock = _number(j['stock']),
      late = _number(j['late']),
      other = [for (final o in (j['other'] as List).cast<Json>()) (quantity: _number(o['quantity']), unitId: o['unitId'] as int)],
      check = j['check'] as bool;

  static double _number(Object? n) => (n! as num).toDouble();

  final int foodId;
  final int unitId;

  /// Cần cho mọi bữa, và phần tủ góp được khi còn hạn vào đúng ngày nấu (BR-05).
  final double need;
  final double have;

  /// Phải mua thêm. Bằng 0 là nhà đã đủ.
  final double buy;

  /// Mua đủ mà không trông vào tủ, khi tủ ghi còn mà thực tế đã hết.
  final double full;

  /// Còn dùng được trong tủ.
  final double stock;

  /// Có trong tủ nhưng hết hạn trước ngày nấu.
  final double late;

  /// Có trong tủ theo đơn vị không đổi được sang đơn vị của dòng này (BR-02).
  final List<({double quantity, int unitId})> other;
  final bool check;

  ({int foodId, int unitId}) get key => (foodId: foodId, unitId: unitId);

  /// Vì sao phải mua chừng đó.
  String why(Fridge fridge, {bool forced = false}) {
    String unit(int id) => fridge.catalog.unitOf(id).name;
    String amount(double q) => '${formatNumber(q)} ${unit(unitId)}';
    if (forced) return 'Bạn chọn vẫn mua. Tủ ghi còn ${amount(stock)}';
    if (buy == 0) return 'Cần ${amount(need)}, nhà còn ${amount(stock)}';
    final notes = [
      if (late > 0) have > 0 ? 'Thêm ${amount(late)} trong tủ nhưng hết hạn trước ngày nấu' : 'Tủ có ${amount(late)} nhưng hết hạn trước ngày nấu',
      if (other.isNotEmpty) 'Tủ có ${[for (final o in other) '${formatNumber(o.quantity)} ${unit(o.unitId)}'].join(', ')}, không đổi được sang ${unit(unitId)}',
    ];
    final first = have > 0
        ? 'Cần ${amount(need)}, nhà còn ${amount(have)}'
        : notes.isEmpty
        ? 'Cần ${amount(need)}, nhà không có'
        : 'Cần ${amount(need)}';
    return [first, ...notes].join('. ');
  }
}

/// Đồ cần cho các bữa trong một khoảng ngày.
class PlanNeeds {
  PlanNeeds.fromJson(Json j)
    : startsOn = parseDay(j['startsOn'] as String),
      endsOn = parseDay(j['endsOn'] as String),
      meals = j['meals'] as int,
      earlier = j['earlier'] as int,
      stamp = j['stamp'] as String,
      rows = [for (final r in (j['rows'] as List).cast<Json>()) Need.fromJson(r)];

  final DateTime startsOn;
  final DateTime endsOn;

  /// Số món đã xếp trong những ngày này.
  final int meals;

  /// Số món nấu trước những ngày này mà dùng chung đồ đang tính là còn trong tủ.
  final int earlier;

  /// Dấu của lần tính này; tủ hay kế hoạch đổi thì máy chủ không nhận dấu cũ.
  final String stamp;
  final List<Need> rows;
}
