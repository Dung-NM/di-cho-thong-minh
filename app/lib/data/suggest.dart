import 'catalog.dart';
import 'cooking.dart';
import 'dates.dart';
import 'fridge.dart';
import 'meals.dart';
import 'models.dart';
import 'text.dart';

/// Một món nấu được từ tủ, máy chủ đã xếp hạng (backend/src/rules/suggest.js).
class Suggestion {
  Suggestion.fromJson(Json j)
    : recipeId = j['recipeId'] as int,
      missing = (j['missing'] as List).cast<int>(),
      spices = (j['spices'] as List).cast<int>(),
      expiring = (j['expiring'] as List).cast<int>();

  final int recipeId;

  /// Mã thực phẩm còn thiếu, gia vị tủ không ghi đủ, và đồ sắp hết hạn mà món này dùng tới.
  final List<int> missing, spices, expiring;

  /// "Đủ đồ · dùng đậu phụ sắp hết hạn", "Mua thêm dứa, me chua".
  String why(Catalog catalog) {
    String names(List<int> ids, int most) {
      final all = [for (final id in ids) midSentence(catalog.foodOf(id).name)];
      return all.length <= most ? all.join(', ') : '${all.take(most).join(', ')} và ${all.length - most} món nữa';
    }

    return [
      if (missing.isEmpty) spices.isEmpty ? 'Đủ đồ' : 'Đủ đồ, xem lại ${names(spices, 2)}' else 'Mua thêm ${names(missing, 2)}',
      if (expiring.isNotEmpty) 'dùng ${names(expiring, 2)} sắp hết hạn',
    ].join(' · ');
  }
}

/// Một món trong thực đơn gợi ý.
class MenuDish {
  MenuDish.fromJson(Json j) : day = parseDay(j['date'] as String), time = MealTime.values.byName(j['meal'] as String), recipeId = j['recipeId'] as int, _others = (j['others'] as List).cast<int>().toList();

  final DateTime day;
  final MealTime time;
  int recipeId;

  /// Người dùng có giữ món này không.
  bool on = true;
  final List<int> _others;

  bool canSwap(Set<int> used) => _others.any((id) => !used.contains(id));

  /// Đổi sang món hợp tiếp theo mà thực đơn chưa có; món cũ xuống cuối để bấm nhiều lần thì quay vòng.
  void swap(Set<int> used) {
    final next = _others.firstWhere((id) => !used.contains(id));
    _others
      ..remove(next)
      ..add(recipeId);
    recipeId = next;
  }
}

/// Lượng còn thiếu để nấu [recipe] cho [people] người, làm tròn lên theo cách đi mua: g và ml hết số lẻ, đồ đếm được thì mua cả củ, cả hộp.
List<Ingredient> shortages(Recipe recipe, int people, Fridge fridge, DateTime today) {
  final catalog = fridge.catalog, out = <Ingredient>[];
  for (final i in recipe.ingredients) {
    final short = shortageOf(i, recipe, people, fridge, today);
    if (short == 0) continue;
    final food = catalog.foodOf(i.foodId), unit = catalog.unitOf(i.unitId), usual = catalog.unitOf(food.unitId);
    final inUsual = convertAmount(food, short, unit, usual);
    final (quantity, to) = inUsual == null ? (short, unit) : (inUsual, usual);
    final factor = to.kind == UnitKind.count ? 1.0 : to.factor!;
    out.add(Ingredient(foodId: food.id, quantity: ((quantity * factor - 1e-6).ceil() / factor * 1000).round() / 1000, unitId: to.id));
  }
  return out;
}
