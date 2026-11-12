import 'package:material_ui/material_ui.dart';

import '../../data/catalog.dart';
import '../../data/fridge.dart';
import '../../ui/buttons.dart';
import '../../ui/inputs.dart';

/// Lọc theo hạn dùng và loại (FR-08). Chọn tới đâu danh sách phía sau đổi tới đó.
class FilterSheet extends StatelessWidget {
  const FilterSheet({super.key, required this.filter, required this.catalog, required this.count, required this.onClear});

  final ValueNotifier<FridgeFilter> filter;
  final Catalog catalog;
  final int Function(FridgeFilter) count;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: filter,
    builder: (context, f, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChoiceGroup<Freshness?>.many(
          label: 'Hạn dùng',
          options: {null: 'Tất cả', for (final k in const [Freshness.expiring, Freshness.expired, Freshness.none]) k: k.label},
          selected: {f.freshness},
          onChanged: (k) => filter.value = filter.value.withFreshness(k),
        ),
        const SizedBox(height: 18),
        ChoiceGroup<int>.many(
          label: 'Loại',
          options: {for (final c in catalog.categories) if (!c.hidden || f.categories.contains(c.id)) c.id: c.name},
          selected: f.categories,
          onChanged: (id) => filter.value = filter.value.toggle(id),
        ),
        const SizedBox(height: 20),
        PrimaryButton('Xem ${count(f)} món', onPressed: () => Navigator.of(context).pop()),
        const SizedBox(height: 8),
        SecondaryButton('Bỏ hết bộ lọc', onPressed: onClear),
      ],
    ),
  );
}
