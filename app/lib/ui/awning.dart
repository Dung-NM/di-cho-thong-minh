import 'package:material_ui/material_ui.dart';

import 'food_art.dart';
import 'headers.dart';
import 'tokens.dart';

/// Mái hiên sạp chợ và hàng rau quả ở đầu màn đăng nhập.
class Awning extends StatelessWidget {
  const Awning({super.key});

  static const _stripes = 8;
  static const _foods = [('raumuong', 58.0), ('dua', 74.0), ('cachua', 54.0), ('caloc', 70.0), ('carot', 58.0), ('trung', 44.0)];

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ColoredBox(
      color: AppColors.surface,
      child: SizedBox(
        height: 176,
        child: Stack(
          children: [
            SizedBox(
              height: 84,
              child: Row(
                children: [
                  for (var i = 0; i < _stripes; i++)
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: i.isEven ? AppColors.green : AppColors.sun,
                          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(25)),
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 14,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 2,
                  children: [for (final (name, size) in _foods) FoodArt(name, size: size)],
                ),
              ),
            ),
            const Positioned(left: 0, right: 0, bottom: 0, child: PatternStrip()),
          ],
        ),
      ),
    ),
  );
}
