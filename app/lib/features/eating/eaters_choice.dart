import 'package:material_ui/material_ui.dart';

import '../../data/home_store.dart';
import '../../ui/inputs.dart';

/// Chọn ai ăn lần này để tránh đúng món họ không ăn được. Nhà một người hoặc chưa ai ghi gì thì không cần hỏi.
class EatersChoice extends StatelessWidget {
  const EatersChoice({super.key, required this.store, required this.selected, required this.onChanged});

  final HomeStore store;
  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;

  static bool isNeeded(HomeStore store) => store.eaters.length > 1 && store.eaters.any((e) => e.hasRules || e.taste.isNotEmpty);

  /// Mã người ăn để gửi đi; null là cả nhà.
  static Set<int>? toSend(HomeStore store, Set<int> selected) => isNeeded(store) ? selected : null;

  @override
  Widget build(BuildContext context) => isNeeded(store)
      ? Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: ChoiceGroup<int>.many(
            label: 'Ai ăn',
            options: {for (final e in store.eaters) e.userId: e.name},
            selected: selected,
            onChanged: (id) => onChanged(selected.contains(id) ? (selected.length > 1 ? {...selected}.difference({id}) : selected) : {...selected, id}),
          ),
        )
      : const SizedBox();
}
