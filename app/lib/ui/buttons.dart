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

class LinkButton extends StatelessWidget {
  const LinkButton(this.label, {super.key, required this.onPressed, this.color = AppColors.green});

  final String label;
  final VoidCallback? onPressed;
  final Color color;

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
    child: Text(label),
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
