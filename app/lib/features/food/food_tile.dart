import 'package:flutter/widgets.dart';

import '../../data/catalog.dart';
import '../../ui/food_art.dart';
import '../../ui/tokens.dart';

/// Tên hình của một món; món tự thêm chưa có hình thì dùng hình của loại.
String artOf(Catalog catalog, Food food) => food.art ?? catalog.categoryOf(food.categoryId).art ?? FoodArt.fallback;

/// Hình của một món trong danh mục; nền theo loại.
class CatalogTile extends StatelessWidget {
  const CatalogTile(this.catalog, this.food, {super.key});

  final Catalog catalog;
  final Food food;

  @override
  Widget build(BuildContext context) => FoodTile(artOf(catalog, food), tint: AppColors.tints[catalog.categoryOf(food.categoryId).art] ?? AppColors.neutral);
}
