import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'buttons.dart';
import 'tokens.dart';

/// Bảng trượt từ dưới lên, luôn có tiêu đề và nút đóng.
Future<T?> showAppSheet<T>(BuildContext context, {required String title, required Widget child}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: AppColors.surface,
  barrierColor: AppColors.scrim,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet))),
  builder: (context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      // chừa chỗ cho bàn phím để không che ô đang nhập
      padding: EdgeInsets.fromLTRB(16, 12, 16, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: Semantics(header: true, child: Text(title, style: AppText.sheetTitle))),
              AppIconButton(icon: LucideIcons.x, label: 'Đóng', onPressed: () => Navigator.of(context).pop()),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    ),
  ),
);

/// Hỏi lại trước khi làm việc khó lấy lại. Trả về true khi người dùng đồng ý.
Future<bool> confirmSheet(BuildContext context, {required String title, required String message, required String confirm, required String cancel, bool danger = false}) async =>
    await showAppSheet<bool>(
      context,
      title: title,
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(message, style: AppText.body),
            const SizedBox(height: 16),
            PrimaryButton(confirm, danger: danger, onPressed: () => Navigator.of(context).pop(true)),
            const SizedBox(height: 8),
            SecondaryButton(cancel, onPressed: () => Navigator.of(context).pop(false)),
          ],
        ),
      ),
    ) ??
    false;

/// Thời gian được hoàn tác, theo FR-07.
const kUndoWindow = Duration(seconds: 10);

/// Thông báo ngắn ở cuối màn hình. Có [onUndo] thì kèm nút hoàn tác trong 10 giây.
void showToast(BuildContext context, String message, {VoidCallback? onUndo, String undoLabel = 'Hoàn tác'}) =>
    showToastOn(ScaffoldMessenger.of(context), message, onUndo: onUndo, undoLabel: undoLabel);

void showToastOn(ScaffoldMessengerState messenger, String message, {VoidCallback? onUndo, String undoLabel = 'Hoàn tác'}) {
  messenger.removeCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message, style: AppText.label.copyWith(color: AppColors.surface, fontWeight: FontWeight.w500)),
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      margin: const EdgeInsets.all(12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
      duration: onUndo == null ? const Duration(seconds: 4) : kUndoWindow,
      persist: false, // hết giờ là tự tắt, kể cả khi có nút
      action: onUndo == null ? null : SnackBarAction(label: undoLabel, textColor: AppColors.toastAction, onPressed: onUndo),
    ),
  );
}
