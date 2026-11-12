import 'package:flutter/widgets.dart';

import '../../data/catalog.dart';
import '../../ui/food_art.dart';
import '../../ui/tokens.dart';

/// Hình của một món trong danh mục; món tự thêm chưa có hình thì dùng hình của loại.
class CatalogTile extends StatelessWidget {
  const CatalogTile(this.catalog, this.food, {super.key});

  final Catalog catalog;
  final Food food;

  @override
  Widget build(BuildContext context) {
    final category = catalog.categoryOf(food.categoryId);
    return FoodTile(food.art ?? category.art ?? FoodArt.fallback, tint: AppColors.tints[category.art] ?? AppColors.neutral);
  }
}
