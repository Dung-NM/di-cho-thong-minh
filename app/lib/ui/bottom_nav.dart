import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

typedef NavItem = ({String label, IconData icon});

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.items, required this.index, required this.onChanged});

  final List<NavItem> items;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    child: Container(
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.divider))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final (i, item) in items.indexed) Expanded(child: _item(item, i == index, () => onChanged(i)))],
          ),
        ),
      ),
    ),
  );

  Widget _item(NavItem item, bool on, VoidCallback onTap) => Semantics(
    button: true,
    selected: on,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.button),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 28,
              decoration: BoxDecoration(color: on ? AppColors.sunSoft : null, borderRadius: BorderRadius.circular(14)),
              child: Icon(item.icon, size: 22, color: on ? AppColors.onSun : AppColors.muted),
            ),
            const SizedBox(height: 3),
            // Bốn nhãn chia đều bề ngang: chữ hệ thống lớn chỉ phóng tới 1,3 lần để không vỡ hàng.
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Text(
                item.label,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: on ? AppText.nav.copyWith(color: AppColors.onSun, fontWeight: FontWeight.w600) : AppText.nav,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
