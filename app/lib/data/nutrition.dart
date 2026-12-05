import 'catalog.dart';
import 'meals.dart';
import 'models.dart';
import 'text.dart';

/// Dinh dưỡng của 100 g thực phẩm mua về, đã bớt xương, vỏ. Nguồn: USDA FoodData Central (backend/src/db/migrations/010_nutrition.sql).
class Nutrition {
  Nutrition.fromJson(Json j) : kcal = _n(j['kcal']), protein = _n(j['protein']), fat = _n(j['fat']), carb = _n(j['carb']), unitGrams = (j['unitGrams'] as num?)?.toDouble();

  static double _n(Object? v) => (v! as num).toDouble();

  final double kcal, protein, fat, carb;

  /// Một quả, một bó, một gói nặng khoảng bao nhiêu gam.
  final double? unitGrams;
}

/// Một phần ăn; [unknown] là những thực phẩm chưa có số liệu nên chưa được cộng vào.
typedef Portions = ({double kcal, double protein, double fat, double carb, List<Food> unknown});

/// Null khi không tính được gì.
Portions? nutritionOf(Recipe recipe, Catalog catalog) {
  var kcal = 0.0, protein = 0.0, fat = 0.0, carb = 0.0;
  final unknown = <Food>[];
  for (final i in recipe.ingredients) {
    final food = catalog.foodOf(i.foodId), unit = catalog.unitOf(i.unitId), n = food.nutrition;
    // 1 ml coi như 1 g.
    final each = unit.kind == UnitKind.count ? food.conversions[unit.id]?.factor ?? (unit.id == food.unitId ? n?.unitGrams : null) : unit.factor;
    if (n == null || each == null) {
      unknown.add(food);
      continue;
    }
    final part = i.quantity * each / 100 / recipe.servings;
    kcal += n.kcal * part;
    protein += n.protein * part;
    fat += n.fat * part;
    carb += n.carb * part;
  }
  return unknown.length == recipe.ingredients.length ? null : (kcal: kcal, protein: protein, fat: fat, carb: carb, unknown: unknown);
}

/// "Khoảng 420 kcal · 25 g đạm · 18 g béo · 30 g đường bột". Làm tròn vì đây là số ước tính.
String nutritionText(Portions p) => 'Khoảng ${formatNumber((p.kcal / 10).round() * 10)} kcal · ${p.protein.round()} g đạm · ${p.fat.round()} g béo · ${p.carb.round()} g đường bột';
