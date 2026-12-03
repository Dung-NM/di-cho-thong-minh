import 'dart:math';

import 'catalog.dart';
import 'fridge.dart';
import 'meals.dart';

/// Một nguyên liệu khi nấu xong: tủ còn bao nhiêu và gợi ý trừ bao nhiêu, cùng theo một đơn vị (FR-14).
class CookLine {
  const CookLine({required this.food, required this.need, required this.needUnit, required this.unit, required this.stock, required this.take});

  final Food food;

  /// Lượng công thức cần cho số người đang chọn.
  final double need;
  final Unit needUnit;

  /// Đơn vị để trừ: theo công thức, trừ khi tủ ghi theo đơn vị không đổi được sang (BR-02).
  final Unit unit;
  final double stock;

  /// Bằng 0 khi không đổi được đơn vị: người dùng tự ghi đã dùng bao nhiêu.
  final double take;

  bool get mismatched => take == 0;
}

/// Lượng một nguyên liệu cần khi nấu cho [people] người.
double needOf(Ingredient i, Recipe recipe, int people) => people == recipe.servings ? i.quantity : tidyAmount(i.quantity * people / recipe.servings);

/// Còn thiếu bao nhiêu theo đơn vị của công thức, 0 là đủ. Tủ ghi theo đơn vị không đổi được thì coi như không có (BR-02).
double shortageOf(Ingredient i, Recipe recipe, int people, Fridge fridge, DateTime today) {
  final food = fridge.catalog.foodOf(i.foodId), unit = fridge.catalog.unitOf(i.unitId), need = needOf(i, recipe, people);
  final have = [for (final s in fridge.stockOf(food, today)) ?convertAmount(food, s.quantity, s.unit, unit)].firstOrNull ?? 0;
  return have >= need * 0.999 ? 0 : need - have;
}

/// Các món trừ được khỏi tủ và những món tủ không có, khi nấu [recipe] cho [people] người. Không đụng tới đồ quá hạn (BR-05).
({List<CookLine> lines, List<Food> missing}) cookLines(Recipe recipe, int people, Fridge fridge, DateTime today) {
  final lines = <CookLine>[], missing = <Food>[];
  for (final i in recipe.ingredients) {
    final food = fridge.catalog.foodOf(i.foodId), unit = fridge.catalog.unitOf(i.unitId), stock = fridge.stockOf(food, today);
    final need = needOf(i, recipe, people);
    if (stock.isEmpty) {
      missing.add(food);
      continue;
    }
    final same = [for (final s in stock) ?convertAmount(food, s.quantity, s.unit, unit)].firstOrNull;
    lines.add(
      same == null
          ? CookLine(food: food, need: need, needUnit: unit, unit: stock.first.unit, stock: stock.first.quantity, take: 0)
          : CookLine(food: food, need: need, needUnit: unit, unit: unit, stock: same, take: min(need, same)),
    );
  }
  return (lines: lines, missing: missing);
}
