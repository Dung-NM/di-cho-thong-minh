import 'package:flutter/services.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'buttons.dart';
import 'tokens.dart';

OutlineInputBorder _border(double radius, Color color, [double width = 1]) =>
    OutlineInputBorder(borderRadius: BorderRadius.circular(radius), borderSide: BorderSide(color: color, width: width));

/// Ô nhập có nhãn luôn hiện ở trên; lỗi hiện ngay dưới ô.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, this.controller, this.hint, this.helper, this.error, this.obscure = false, this.keyboardType, this.textInputAction, this.onChanged, this.onSubmitted, this.trailing, this.autofillHints, this.inputFormatters, this.textCapitalization = TextCapitalization.none});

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
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 6), child: ExcludeSemantics(child: Text(label, style: AppText.label)))),
          // Nút cao 48 cho dễ bấm; hạ xuống để chữ ngang hàng với nhãn. Chữ to thì nhãn đã cao, không hạ nữa kẻo đè ô nhập.
          if (trailing != null)
            Transform.translate(offset: Offset(0, (18 - MediaQuery.textScalerOf(context).scale(21) / 2).clamp(0, 8)), child: trailing),
        ],
      ),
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
          inputFormatters: inputFormatters,
          textCapitalization: textCapitalization,
          autocorrect: textCapitalization != TextCapitalization.none,
          enableSuggestions: !obscure,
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

/// Ô mật khẩu: ẩn ký tự, bấm Hiện để xem lại.
class PasswordField extends StatefulWidget {
  const PasswordField({super.key, required this.label, required this.controller, this.helper, this.error, this.isNew = false, this.onChanged, this.onSubmitted});

  final String label;
  final TextEditingController controller;
  final String? helper;
  final String? error;

  /// Mật khẩu đang đặt mới, để trình quản lý mật khẩu gợi ý đúng.
  final bool isNew;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => LabeledField(
    label: widget.label,
    controller: widget.controller,
    helper: widget.helper,
    error: widget.error,
    obscure: _hidden,
    keyboardType: TextInputType.visiblePassword,
    textInputAction: TextInputAction.done,
    autofillHints: [widget.isNew ? AutofillHints.newPassword : AutofillHints.password],
    onChanged: widget.onChanged,
    onSubmitted: widget.onSubmitted,
    trailing: LinkButton(_hidden ? 'Hiện' : 'Ẩn', onPressed: () => setState(() => _hidden = !_hidden)),
  );
}

/// Ô nhập mã 6 số gửi qua email.
class CodeField extends StatelessWidget {
  const CodeField({super.key, required this.controller, this.error, this.onChanged, this.onSubmitted});

  final TextEditingController controller;
  final String? error;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => LabeledField(
    label: 'Mã 6 số',
    hint: '000000',
    controller: controller,
    error: error,
    keyboardType: TextInputType.number,
    textInputAction: TextInputAction.done,
    autofillHints: const [AutofillHints.oneTimeCode],
    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
    onChanged: onChanged,
    onSubmitted: onSubmitted,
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

/// Nhóm nút chọn một, có nhãn ở trên, tự xuống dòng khi hết chỗ.
class ChoiceGroup<T> extends StatelessWidget {
  const ChoiceGroup({super.key, required this.label, required this.options, required this.selected, required this.onChanged});

  final String label;
  final Map<T, String> options;
  final T? selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: label,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Text(label, style: AppText.label)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final MapEntry(:key, :value) in options.entries) ChoicePill(value, selected: key == selected, onTap: () => onChanged(key))],
        ),
      ],
    ),
  );
}

/// Nhãn bên trái, nút điều chỉnh bên phải; chữ to thì nút xuống dòng dưới.
class SettingLine extends StatelessWidget {
  const SettingLine({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: kMinTouch, minWidth: double.infinity),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [Text(label, style: AppText.label), child],
    ),
  );
}

/// Bật tắt; bấm vào chữ cũng được.
class SwitchLine extends StatelessWidget {
  const SwitchLine({super.key, required this.label, required this.value, required this.onChanged});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: () => onChanged(!value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: kMinTouch),
        child: Row(
          children: [
            Expanded(child: Text(label, style: AppText.label)),
            const SizedBox(width: 12),
            Switch(
              value: value,
              onChanged: onChanged,
              activeTrackColor: AppColors.green,
              inactiveThumbColor: AppColors.chevron,
              inactiveTrackColor: AppColors.surface,
              trackOutlineColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.green : AppColors.chevron),
            ),
          ],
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
