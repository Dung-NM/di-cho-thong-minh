import 'package:material_ui/material_ui.dart';

import '../../data/cooking.dart';
import '../../data/fridge.dart';
import '../../data/meals.dart';
import '../../data/nutrition.dart';
import '../../data/text.dart';
import '../../ui/panels.dart';
import '../../ui/tokens.dart';
import '../food/food_tile.dart';

/// Nguyên liệu và cách nấu của một công thức, kèm nhà còn hay thiếu, tính cho [people] người.
class RecipeView extends StatelessWidget {
  const RecipeView({super.key, required this.recipe, required this.people, required this.fridge, required this.today, this.afterIngredients});

  final Recipe recipe;
  final int people;
  final Fridge fridge;
  final DateTime today;
  final Widget? afterIngredients;

  /// "Nhà còn 200 g, thiếu 300 g".
  Widget _stock(Ingredient i) {
    final short = shortageOf(i, recipe, people, fridge, today), have = fridge.stockText(fridge.catalog.foodOf(i.foodId), today);
    if (have == null) return Text('Nhà không có', style: AppText.small);
    if (short == 0) return Text(have, style: AppText.small);
    return Text('$have, thiếu ${formatNumber(tidyAmount(short))} ${fridge.catalog.unitOf(i.unitId).name}', style: AppText.small.copyWith(color: AppColors.warning));
  }

  @override
  Widget build(BuildContext context) {
    final steps = recipe.stepList, nutrition = nutritionOf(recipe, fridge.catalog);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text('Nguyên liệu', style: AppText.section)),
        const SizedBox(height: 8),
        Panel(
          children: [
            for (final i in recipe.ingredients)
              if (fridge.catalog.foodOf(i.foodId) case final food)
                MergeSemantics(
                  child: ListRow(
                    leading: CatalogTile(fridge.catalog, food),
                    title: food.name,
                    detail: _stock(i),
                    trailing: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 130),
                      child: Text(recipe.amountText(i, people, fridge), textAlign: TextAlign.end, style: AppText.rowTitle),
                    ),
                  ),
                ),
          ],
        ),
        ?afterIngredients,
        const SizedBox(height: 20),
        Semantics(header: true, child: Text('Cách nấu', style: AppText.section)),
        const SizedBox(height: 10),
        if (steps.isEmpty) Text('Chưa ghi cách nấu.', style: AppText.body.copyWith(color: AppColors.muted)),
        for (final (i, step) in steps.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: MediaQuery.textScalerOf(context).scale(steps.length > 9 ? 24 : 16) + 8,
                    child: Text('${i + 1}', style: AppText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.green)),
                  ),
                  Expanded(child: Text(step, style: AppText.body)),
                ],
              ),
            ),
          ),
        if (nutrition != null) ...[
          const SizedBox(height: 8),
          Semantics(header: true, child: Text('Dinh dưỡng mỗi người', style: AppText.section)),
          const SizedBox(height: 6),
          Text(nutritionText(nutrition), style: AppText.body),
          const SizedBox(height: 4),
          Text(
            [
              'Ước tính từ nguyên liệu, chưa kể gia vị nêm thêm.',
              if (nutrition.unknown.isNotEmpty) 'Chưa có số liệu của ${[for (final f in nutrition.unknown) midSentence(f.name)].join(', ')}.',
              'Nguồn: USDA FoodData Central.',
            ].join(' '),
            style: AppText.small,
          ),
        ],
      ],
    );
  }
}
