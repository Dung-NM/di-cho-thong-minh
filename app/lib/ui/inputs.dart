import 'package:flutter/services.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../data/dates.dart';
import '../data/text.dart';
import 'buttons.dart';
import 'tokens.dart';

OutlineInputBorder _border(double radius, Color color, [double width = 1]) =>
    OutlineInputBorder(borderRadius: BorderRadius.circular(radius), borderSide: BorderSide(color: color, width: width));

/// Ô nhập có nhãn luôn hiện ở trên; lỗi hiện ngay dưới ô.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, this.controller, this.hint, this.helper, this.error, this.obscure = false, this.keyboardType, this.textInputAction, this.onChanged, this.onSubmitted, this.trailing, this.autofillHints, this.inputFormatters, this.textCapitalization = TextCapitalization.none, this.minLines});

  final String label;
  final TextEditingController? controller;
  final String? hint;

  /// Có số này thì ô viết được nhiều dòng, cao ít nhất bấy nhiêu dòng.
  final int? minLines;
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
          minLines: minLines,
          maxLines: minLines == null ? 1 : null,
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
        FieldError(error!)
      else if (helper != null)
        Padding(padding: const EdgeInsets.only(top: 6), child: Text(helper!, style: AppText.small)),
    ],
  );
}

/// Lỗi của một ô, nằm ngay dưới ô đó.
class FieldError extends StatelessWidget {
  const FieldError(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(LucideIcons.circleAlert, size: 18, color: AppColors.danger),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: AppText.small.copyWith(color: AppColors.danger))),
        ],
      ),
    ),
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
  Widget build(BuildContext context) => controller == null ? _field(null) : ValueListenableBuilder(valueListenable: controller!, builder: (_, value, _) => _field(value.text.isEmpty ? null : _clear));

  void _clear() {
    controller!.clear();
    onChanged?.call('');
  }

  Widget _field(VoidCallback? clear) => TextField(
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
      suffixIcon: clear == null ? null : AppIconButton(icon: LucideIcons.x, label: 'Xóa chữ đang tìm', color: AppColors.muted, size: 20, onPressed: clear),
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

/// Hàng nút chọn một, trượt ngang khi hết chỗ.
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({super.key, required this.options, required this.isSelected, required this.onChanged});

  final Map<T, String> options;
  final bool Function(T) isSelected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      children: [
        for (final (i, MapEntry(:key, :value)) in options.entries.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          ChoicePill(value, selected: isSelected(key), onTap: () => onChanged(key)),
        ],
      ],
    ),
  );
}

/// Nhóm nút chọn, có nhãn ở trên, tự xuống dòng khi hết chỗ. Chọn được nhiều thì dùng [ChoiceGroup.many].
class ChoiceGroup<T> extends StatelessWidget {
  ChoiceGroup({super.key, required this.label, required this.options, required T? selected, required this.onChanged, this.error}) : selected = {?selected};
  const ChoiceGroup.many({super.key, required this.label, required this.options, required this.selected, required this.onChanged, this.error});

  final String label;
  final Map<T, String> options;
  final Set<T> selected;
  final ValueChanged<T> onChanged;
  final String? error;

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
          children: [for (final MapEntry(:key, :value) in options.entries) ChoicePill(value, selected: selected.contains(key), onTap: () => onChanged(key))],
        ),
        if (error != null) FieldError(error!),
      ],
    ),
  );
}

/// Nhãn bên trái, nút điều chỉnh bên phải; chữ to thì nút xuống dòng dưới.
class SettingLine extends StatelessWidget {
  const SettingLine({super.key, required this.label, required this.child, this.labelStyle});

  final String label;
  final TextStyle? labelStyle;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: kMinTouch, minWidth: double.infinity),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [Text(label, style: labelStyle ?? AppText.label), child],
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
  const QuantityStepper({super.key, required this.value, required this.onMinus, required this.onPlus, this.minusLabel = 'Giảm', this.plusLabel = 'Tăng', this.minValueWidth = 72, this.onValue, this.valueLabel});

  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  final String minusLabel;
  final String plusLabel;
  final double minValueWidth;

  /// Bấm vào số để nhập cách khác, ví dụ mở lịch. [valueLabel] nói cho trình đọc màn hình biết bấm để làm gì.
  final VoidCallback? onValue;
  final String? valueLabel;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      AppIconButton(icon: LucideIcons.minus, label: minusLabel, onPressed: onMinus, bordered: true, size: 20),
      Flexible(
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: minValueWidth),
          child: onValue == null
              ? Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: _text(AppColors.ink))
              : MergeSemantics(
                  child: Semantics(
                    button: true,
                    label: valueLabel,
                    child: InkWell(
                      onTap: onValue,
                      borderRadius: BorderRadius.circular(AppRadius.field),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: kMinTouch),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Center(widthFactor: 1, heightFactor: 1, child: _text(AppColors.green)),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
      AppIconButton(icon: LucideIcons.plus, label: plusLabel, onPressed: onPlus, bordered: true, size: 20),
    ],
  );

  Widget _text(Color color) => Semantics(liveRegion: true, child: Text(value, textAlign: TextAlign.center, style: AppText.value.copyWith(color: color)));
}

/// Số lượng gõ được, có nút cộng trừ hai bên; đơn vị bấm để đổi nếu có [onUnit].
class AmountField extends StatelessWidget {
  const AmountField({super.key, required this.controller, required this.unit, this.onUnit, required this.onMinus, required this.onPlus, required this.onChanged, this.hasError = false});

  final TextEditingController controller;
  final String unit;

  /// Null là đơn vị không đổi được ở đây.
  final VoidCallback? onUnit;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  final ValueChanged<String> onChanged;
  final bool hasError;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.3, // để cả ô số, đơn vị và hai nút còn nằm trên một dòng
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIconButton(icon: LucideIcons.minus, label: 'Giảm số lượng', onPressed: onMinus, bordered: true, size: 20),
        const SizedBox(width: 4),
        SizedBox(
          width: 72,
          child: Semantics(
            label: 'Số lượng',
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9.,]')), LengthLimitingTextInputFormatter(11)],
              textAlign: TextAlign.center,
              style: AppText.value,
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: AppColors.surface,
                constraints: const BoxConstraints(minHeight: kMinTouch),
                contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 13),
                enabledBorder: _border(AppRadius.field, hasError ? AppColors.danger : AppColors.controlBorder),
                focusedBorder: _border(AppRadius.field, hasError ? AppColors.danger : AppColors.green, 2),
              ),
            ),
          ),
        ),
        if (onUnit == null)
          Flexible(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(unit, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.value),
            ),
          )
        else
          Flexible(
          child: Semantics(
            button: true,
            label: 'Đổi đơn vị, đang là $unit',
            excludeSemantics: true,
            onTap: onUnit,
            child: InkWell(
              onTap: onUnit,
              borderRadius: BorderRadius.circular(AppRadius.field),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: kMinTouch, minWidth: kMinTouch),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(child: Text(unit, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.value.copyWith(color: AppColors.green))),
                      const Icon(LucideIcons.chevronDown, size: 16, color: AppColors.green),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        AppIconButton(icon: LucideIcons.plus, label: 'Tăng số lượng', onPressed: onPlus, bordered: true, size: 20),
      ],
    ),
  );
}

/// Ô nhập số tiền, tự chấm hàng nghìn khi gõ.
class MoneyField extends StatelessWidget {
  const MoneyField({super.key, required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  static final _format = TextInputFormatter.withFunction((_, next) {
    final digits = next.text.replaceAll(RegExp('[^0-9]'), '').replaceFirst(RegExp('^0+(?=.)'), '');
    final text = digits.isEmpty ? '' : formatNumber(int.parse(digits.length > 9 ? digits.substring(0, 9) : digits));
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  });

  static String textOf(int? amount) => amount == null ? '' : formatNumber(amount);
  static int? amountOf(String text) => int.tryParse(text.replaceAll('.', ''));

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.3,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [SizedBox(width: 140, child: _field()), Text('đ', style: AppText.value)],
    ),
  );

  Widget _field() => Semantics(
      label: label,
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        inputFormatters: [_format],
        textAlign: TextAlign.end,
        style: AppText.value,
        decoration: InputDecoration(
          hintText: '0',
          hintStyle: AppText.value.copyWith(color: AppColors.chevron),
          filled: true,
          fillColor: AppColors.surface,
          constraints: const BoxConstraints(minHeight: kMinTouch),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          enabledBorder: _border(AppRadius.field, AppColors.controlBorder),
          focusedBorder: _border(AppRadius.field, AppColors.green, 2),
        ),
      ),
  );
}

/// Bảy ngày để chọn một, bắt đầu từ hôm nay hoặc [start]; hôm nay ghi là "Nay". Nhiều hơn 7 ngày thì trượt ngang.
class DayPicker extends StatelessWidget {
  const DayPicker({super.key, required this.today, required this.selected, required this.onChanged, this.start, this.count = 7});

  final DateTime today;
  final DateTime? start;
  final int count;
  final DateTime selected;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.3,
    child: LayoutBuilder(
      builder: (context, box) {
        // Máy hẹp thì trượt ngang. Còn ngày phía sau thì để lộ nửa ô cho biết là trượt được.
        final width = (box.maxWidth / (count > 7 ? 7.5 : 7)).clamp(kMinTouch, double.infinity);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [for (var i = 0; i < count; i++) SizedBox(width: width, child: _day(addDays(start ?? today, i)))],
          ),
        );
      },
    ),
  );

  Widget _day(DateTime day) {
    final on = day == selected, color = on ? AppColors.surface : AppColors.ink;
    return Semantics(
      button: true,
      selected: on,
      label: '${weekdayShort(day)} ${shortDate(day)}',
      excludeSemantics: true,
      onTap: () => onChanged(day),
      // Khe hở giữa hai ô cũng bấm được, để mỗi ngày đủ rộng cho ngón tay.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(day),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2.5),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              color: on ? AppColors.green : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.field),
              border: Border.all(color: on ? AppColors.green : AppColors.controlBorder),
            ),
            child: Column(
              children: [
                Text(day == today ? 'Nay' : weekdayShort(day), style: AppText.nav.copyWith(color: color)),
                Text('${day.day}', style: AppText.section.copyWith(color: color)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Chọn một khoảng trong 14 ngày tới. Ngày đầu và ngày cuối nền xanh đậm, các ngày ở giữa nền nhạt.
class DayRangePicker extends StatelessWidget {
  const DayRangePicker({super.key, required this.today, required this.from, required this.to, required this.marked, required this.onTap});

  static const _count = 14;

  final DateTime today;
  final DateTime from;
  final DateTime to;

  /// Những ngày có chấm bên dưới.
  final Set<DateTime> marked;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.3,
    child: LayoutBuilder(
      builder: (context, box) {
        final columns = (box.maxWidth / kMinTouch).floor().clamp(4, 7); // máy hẹp thì mỗi hàng ít ngày hơn
        return Wrap(children: [for (var i = 0; i < _count; i++) SizedBox(width: box.maxWidth / columns - 0.001, child: _day(addDays(today, i)))]);
      },
    ),
  );

  Widget _day(DateTime day) {
    final edge = day == from || day == to, inside = !day.isBefore(from) && !day.isAfter(to), dot = marked.contains(day);
    final color = edge ? AppColors.surface : AppColors.ink;
    return Semantics(
      button: true,
      selected: inside,
      label: '${weekdayShort(day)} ${shortDate(day)}${dot ? ', có món' : ''}',
      excludeSemantics: true,
      onTap: () => onTap(day),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(day),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
          child: Container(
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: edge
                  ? AppColors.green
                  : inside
                  ? AppColors.goodBackground
                  : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.field),
              border: Border.all(color: edge ? AppColors.green : AppColors.controlBorder),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(day == today ? 'Nay' : weekdayShort(day), style: AppText.nav.copyWith(color: color)),
                Text('${day.day}', style: AppText.section.copyWith(color: color)),
                const SizedBox(height: 2),
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: !dot
                        ? const Color(0x00000000)
                        : edge
                        ? AppColors.surface
                        : AppColors.green,
                  ),
                  child: const SizedBox.square(dimension: 6),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Nấu cho 4 người", bấm cộng trừ để đổi.
class PeopleLine extends StatelessWidget {
  const PeopleLine({super.key, required this.label, required this.value, required this.onChanged, this.min = 1, this.max = 100});

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) => SettingLine(
    label: label,
    child: QuantityStepper(
      value: '$value người',
      minusLabel: 'Bớt một người',
      plusLabel: 'Thêm một người',
      onMinus: value > min ? () => onChanged(value - 1) : null,
      onPlus: value < max ? () => onChanged(value + 1) : null,
    ),
  );
}
