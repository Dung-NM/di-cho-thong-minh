import 'package:flutter/widgets.dart';

import 'food_art.dart';
import 'tokens.dart';

/// Màn hình chưa có gì: hình, một câu nói rõ, một câu chỉ việc nên làm.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, required this.message, this.art = const [], this.icon});

  final String title;
  final String message;
  final List<String> art;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    // Vừa màn hình thì nằm giữa; chữ quá lớn thì cuộn được.
    builder: (context, box) => SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: (box.maxHeight - 48).clamp(0, double.infinity), minWidth: double.infinity),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            EmptyContent(title: title, message: message, art: art, icon: icon),
          ],
        ),
      ),
    ),
  );
}

/// Phần giữa của [EmptyState], để đặt được vào một trang còn nội dung khác bên dưới.
class EmptyContent extends StatelessWidget {
  const EmptyContent({super.key, required this.title, required this.message, this.art = const [], this.icon});

  final String title;
  final String message;
  final List<String> art;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (icon != null)
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(color: AppColors.sunSoft, borderRadius: BorderRadius.circular(17)),
          child: Icon(icon, size: 30, color: AppColors.onSun),
        )
      else
        Wrap(spacing: 8, children: [for (final a in art) FoodArt(a, size: 68)]),
      const SizedBox(height: 20),
      Text(title, textAlign: TextAlign.center, style: AppText.sheetTitle),
      const SizedBox(height: 12),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 290),
        child: Text(message, textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.muted)),
      ),
    ],
  );
}
