import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

Widget _content(String label, IconData? icon) => Row(
  mainAxisSize: MainAxisSize.min,
  mainAxisAlignment: MainAxisAlignment.center,
  children: [
    if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
    Flexible(child: Text(label, textAlign: TextAlign.center)),
  ],
);

final _spinner = Semantics(
  label: 'Đang xử lý',
  child: const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.onDisabled)),
);

final _shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button));

/// Việc chính của màn hình, mỗi màn chỉ có một. [busy] khóa nút trong lúc chờ để không gửi hai lần.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.label, {super.key, required this.onPressed, this.icon, this.danger = false, this.busy = false});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool danger;
  final bool busy;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: danger ? AppColors.danger : AppColors.green,
      foregroundColor: AppColors.surface,
      disabledBackgroundColor: AppColors.disabled,
      disabledForegroundColor: AppColors.onDisabled,
      minimumSize: const Size(double.infinity, 54),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      textStyle: AppText.button,
      shape: _shape,
    ),
    child: busy ? _spinner : _content(label, icon),
  );
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton(this.label, {super.key, required this.onPressed, this.icon, this.color = AppColors.ink, this.busy = false});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color color;
  final bool busy;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: busy ? null : onPressed,
    style: OutlinedButton.styleFrom(
      backgroundColor: AppColors.surface,
      foregroundColor: color,
      disabledForegroundColor: AppColors.onDisabled,
      side: const BorderSide(color: AppColors.controlBorder),
      minimumSize: const Size(double.infinity, 50),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      textStyle: AppText.button,
      shape: _shape,
    ),
    child: busy ? _spinner : _content(label, icon),
  );
}

/// Hai nút cạnh nhau, việc chính bên phải. Chữ to hoặc máy hẹp thì xếp chồng, việc chính ở trên.
class ButtonPair extends StatelessWidget {
  const ButtonPair({super.key, required this.secondary, required this.primary, this.primaryFlex = 1});

  final Widget secondary;
  final Widget primary;

  /// Lớn hơn 1 là nút chính rộng hơn, khi chữ trên nút dài.
  final double primaryFlex;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) < 340) {
      return Column(mainAxisSize: MainAxisSize.min, children: [primary, const SizedBox(height: 8), secondary]);
    }
    return Row(children: [Expanded(flex: 10, child: secondary), const SizedBox(width: 10), Expanded(flex: (10 * primaryFlex).round(), child: primary)]);
  }
}

/// Vòng tròn để đánh dấu một món trong danh sách.
class TickCircle extends StatelessWidget {
  const TickCircle({super.key, required this.checked, required this.label, required this.onPressed});

  final bool checked;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: checked,
    child: IconButton(
      onPressed: onPressed,
      tooltip: label,
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(fixedSize: const Size.square(kMinTouch), minimumSize: const Size.square(kMinTouch)),
      icon: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: checked ? AppColors.green : AppColors.surface,
          border: Border.all(color: checked ? AppColors.green : AppColors.chevron, width: 2),
        ),
        child: checked ? const Icon(LucideIcons.check, size: 18, color: AppColors.surface) : null,
      ),
    ),
  );
}

class LinkButton extends StatelessWidget {
  const LinkButton(this.label, {super.key, required this.onPressed, this.color = AppColors.green, this.semanticLabel});

  final String label;
  final VoidCallback? onPressed;
  final Color color;

  /// Đọc cho trình đọc màn hình khi có nhiều nút cùng chữ.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: color,
      disabledForegroundColor: AppColors.muted,
      minimumSize: const Size(kMinTouch, kMinTouch),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      textStyle: AppText.label,
      shape: _shape,
    ),
    child: Text(label, semanticsLabel: semanticLabel),
  );
}

/// Nút chỉ có biểu tượng. [label] bắt buộc để trình đọc màn hình đọc được.
class AppIconButton extends StatelessWidget {
  const AppIconButton({super.key, required this.icon, required this.label, required this.onPressed, this.color = AppColors.ink, this.background, this.bordered = false, this.size = 22});

  /// Nút cộng màu vàng để thêm một món.
  const AppIconButton.add({super.key, required this.label, required this.onPressed}) : icon = LucideIcons.plus, color = AppColors.onSun, background = AppColors.sunSoft, bordered = false, size = 22;

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color? background;
  final bool bordered;
  final double size;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: label,
    icon: Icon(icon, size: size),
    style: IconButton.styleFrom(
      foregroundColor: color,
      disabledForegroundColor: AppColors.chevron,
      backgroundColor: background ?? (bordered ? AppColors.surface : null),
      fixedSize: const Size.square(kMinTouch),
      minimumSize: const Size.square(kMinTouch),
      padding: EdgeInsets.zero,
      side: bordered ? const BorderSide(color: AppColors.controlBorder) : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(bordered ? AppRadius.field : AppRadius.button)),
    ),
  );
}

/// Ô đánh dấu giữ hay bỏ một dòng; bấm vào cả dòng nên ô chỉ để nhìn.
class CheckBox extends StatelessWidget {
  const CheckBox(this.on, {super.key});

  final bool on;

  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 26,
    decoration: BoxDecoration(
      color: on ? AppColors.green : AppColors.surface,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: on ? AppColors.green : AppColors.chevron, width: 2),
    ),
    child: on ? const Icon(LucideIcons.check, size: 18, color: AppColors.surface) : null,
  );
}
