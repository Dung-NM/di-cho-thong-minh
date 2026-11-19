import 'package:flutter/foundation.dart';

import 'dates.dart';
import 'fridge.dart';
import 'models.dart';
import 'text.dart';

/// Số người ăn một món, cũng là khoảng máy chủ nhận.
const kMinServings = 1, kMaxServings = 100, kUsualServings = 4;

/// [name] là giá trị máy chủ dùng.
enum MealTime {
  breakfast('Sáng'),
  lunch('Trưa'),
  dinner('Tối');

  const MealTime(this.label);

  final String label;
}

/// Một nguyên liệu, lượng tính cho số người của công thức.
@immutable
class Ingredient {
  const Ingredient({required this.foodId, required this.quantity, required this.unitId});

  Ingredient.fromJson(Json j) : foodId = j['foodId'] as int, quantity = (j['quantity'] as num).toDouble(), unitId = j['unitId'] as int;

  final int foodId;
  final double quantity;
  final int unitId;

  Json toJson() => {'foodId': foodId, 'quantity': quantity, 'unitId': unitId};
}

/// FR-10.
class Recipe {
  Recipe.fromJson(Json j)
    : id = j['id'] as int,
      name = j['name'] as String,
      servings = j['servings'] as int,
      steps = j['steps'] as String,
      version = j['version'] as int,
      ingredients = [for (final x in (j['ingredients'] as List).cast<Json>()) Ingredient.fromJson(x)];

  final int id;
  final String name;
  final int servings;

  /// Mỗi dòng một bước.
  final String steps;
  final int version;
  final List<Ingredient> ingredients;

  List<String> get stepList => [for (final s in steps.split('\n')) if (s.isNotEmpty) s];

  /// "750 g" khi nấu cho [people] người.
  String amountText(Ingredient i, int people, Fridge fridge) {
    final quantity = people == servings ? i.quantity : tidyAmount(i.quantity * people / servings);
    return '${formatNumber(quantity)} ${fridge.catalog.unitOf(i.unitId).name}';
  }
}

/// Bớt phần lẻ sau khi chia theo số người: 833,333 g thành 833 g, 0,333 quả thành 0,33 quả.
double tidyAmount(double q) {
  final scale = q >= 100 ? 1 : q >= 10 ? 10 : q >= 0.1 ? 100 : 1000;
  final n = (q * scale).round() / scale;
  return n > 0 ? n : 0.001;
}

/// Một món đã xếp vào một bữa (FR-11).
class Meal {
  Meal.fromJson(Json j)
    : id = j['id'] as int,
      day = parseDay(j['date'] as String),
      time = MealTime.values.byName(j['meal'] as String),
      recipeId = j['recipeId'] as int,
      servings = j['servings'] as int,
      version = j['version'] as int;

  final int id;
  final DateTime day;
  final MealTime time;
  final int recipeId;
  final int servings;
  final int version;
}

/// Trang lịch: mỗi trang 7 ngày, trang 0 bắt đầu từ hôm nay để không mở ra toàn ngày đã qua.
const kDaysPerPage = 7;

/// Xem lại được 8 tuần, xếp trước được gần một năm; máy chủ cũng chỉ nhận trong khoảng này.
const kFirstPage = -8, kLastPage = 51;

int pageOf(DateTime day, DateTime today) => (daysBetween(today, day) / kDaysPerPage).floor();
List<DateTime> planDays(DateTime today, int page) => [for (var i = 0; i < kDaysPerPage; i++) addDays(today, page * kDaysPerPage + i)];

/// "T3 29/12"
String dayText(DateTime d) => '${weekdayShort(d)} ${shortDate(d)}';

/// Hình của vài món quen, nhận ra theo tên; món khác dùng hình nguyên liệu đầu tiên.
const _dishes = {
  'canh chua': 'r_canhchua', 'bo xao': 'r_boxao', 'rau muong': 'r_raumuong', 'suon ram': 'r_suonram', 'suon rim': 'r_suonram', //
  'trung chien': 'r_trungchien', 'canh khoai': 'r_canhkhoai', 'ga ham': 'r_gaham',
};

String? dishArt(String name) {
  final text = plain(name);
  return _dishes.entries.where((e) => text.contains(e.key)).firstOrNull?.value;
}
