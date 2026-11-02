import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'buttons.dart';
import 'tokens.dart';

OutlineInputBorder _border(double radius, Color color, [double width = 1]) =>
    OutlineInputBorder(borderRadius: BorderRadius.circular(radius), borderSide: BorderSide(color: color, width: width));

/// Ô nhập có nhãn luôn hiện ở trên; lỗi hiện ngay dưới ô.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, this.controller, this.hint, this.helper, this.error, this.obscure = false, this.keyboardType, this.textInputAction, this.onChanged, this.onSubmitted, this.trailing, this.autofillHints});

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? helper;
  final String? error;
  final bool obscure;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Widget? trailing;
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(children: [Expanded(child: ExcludeSemantics(child: Text(label, style: AppText.label))), ?trailing]),
      const SizedBox(height: 6),
      Semantics(
        label: label,
        child: TextField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          autofillHints: autofillHints,
          style: AppText.body,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: AppText.body.copyWith(color: AppColors.chevron),
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            enabledBorder: _border(AppRadius.field, error == null ? AppColors.controlBorder : AppColors.danger),
            focusedBorder: _border(AppRadius.field, error == null ? AppColors.green : AppColors.danger, 2),
          ),
        ),
      ),
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Semantics(
            liveRegion: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(LucideIcons.circleAlert, size: 18, color: AppColors.danger),
                const SizedBox(width: 6),
                Expanded(child: Text(error!, style: AppText.small.copyWith(color: AppColors.danger))),
              ],
            ),
          ),
        )
      else if (helper != null)
        Padding(padding: const EdgeInsets.only(top: 6), child: Text(helper!, style: AppText.small)),
    ],
  );
}

class SearchField extends StatelessWidget {
  const SearchField({super.key, required this.hint, this.controller, this.onChanged});

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    textInputAction: TextInputAction.search,
    style: AppText.body,
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: AppText.body.copyWith(color: AppColors.chevron),
      filled: true,
      fillColor: AppColors.surface,
      prefixIcon: const Icon(LucideIcons.search, size: 22, color: AppColors.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: _border(AppRadius.button, AppColors.controlBorder),
      focusedBorder: _border(AppRadius.button, AppColors.green, 2),
    ),
  );
}

/// Nút chọn bo tròn: nơi cất, loại, đơn vị...
class ChoicePill extends StatelessWidget {
  const ChoicePill(this.label, {super.key, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? AppColors.green : AppColors.surface,
      shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.green : AppColors.controlBorder)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMinTouch, minWidth: kMinTouch),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(label, style: AppText.label.copyWith(fontWeight: FontWeight.w500, color: selected ? AppColors.surface : AppColors.ink)),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Chuyển giữa hai, ba phần trong cùng một tab.
class SegmentedTabs extends StatelessWidget {
  const SegmentedTabs({super.key, required this.labels, required this.index, required this.onChanged});

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: AppColors.track, borderRadius: BorderRadius.circular(AppRadius.button + 2)),
    child: Row(
      children: [
        for (final (i, label) in labels.indexed) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: Semantics(
              button: true,
              selected: i == index,
              child: Material(
                color: i == index ? AppColors.surface : const Color(0x00000000),
                borderRadius: BorderRadius.circular(AppRadius.field),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onChanged(i),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: kMinTouch),
                    child: Center(
                      heightFactor: 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                        child: Text(label, textAlign: TextAlign.center, style: AppText.label.copyWith(fontWeight: i == index ? FontWeight.w600 : FontWeight.w500)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// Nút trừ, số, nút cộng. [onMinus] là null thì nút trừ bị khóa.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({super.key, required this.value, required this.onMinus, required this.onPlus, this.minusLabel = 'Giảm', this.plusLabel = 'Tăng', this.minValueWidth = 72});

  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  final String minusLabel;
  final String plusLabel;
  final double minValueWidth;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      AppIconButton(icon: LucideIcons.minus, label: minusLabel, onPressed: onMinus, bordered: true, size: 20),
      Flexible(
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: minValueWidth),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Semantics(liveRegion: true, child: Text(value, textAlign: TextAlign.center, style: AppText.value)),
          ),
        ),
      ),
      AppIconButton(icon: LucideIcons.plus, label: plusLabel, onPressed: onPlus, bordered: true, size: 20),
    ],
  );
}
