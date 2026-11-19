import 'package:flutter/widgets.dart';

import '../../data/home_store.dart';
import '../../data/meals.dart';
import '../../ui/food_art.dart';
import '../../ui/tokens.dart';
import '../food/food_tile.dart';

/// Tên hình của một món ăn.
String artOfDish(HomeStore store, Recipe recipe) => dishArt(recipe.name) ?? artOf(store.fridge!.catalog, store.fridge!.catalog.foodOf(recipe.ingredients.first.foodId));

/// Hình món ăn, nền theo loại của nguyên liệu đầu tiên.
class DishTile extends StatelessWidget {
  const DishTile(this.store, this.recipe, {super.key});

  final HomeStore store;
  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    final c = store.fridge!.catalog;
    return FoodTile(artOfDish(store, recipe), tint: AppColors.tints[c.categoryOf(c.foodOf(recipe.ingredients.first.foodId).categoryId).art] ?? AppColors.neutral);
  }
}
