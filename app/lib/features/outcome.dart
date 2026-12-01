import 'package:flutter/widgets.dart';

import '../data/api_client.dart';
import '../ui/overlays.dart';

/// Kết quả của một việc, để màn đứng sau báo lại sau khi màn này đóng.
class Outcome {
  const Outcome(this.message, {this.undo, this.undone, this.showDay});

  final String message;

  /// Có thì kèm nút Hoàn tác.
  final Future<void> Function()? undo;

  /// Câu báo khi hoàn tác xong.
  final String? undone;

  /// Mở kế hoạch ở tuần có ngày này.
  final DateTime? showDay;
}

/// Báo kết quả kèm nút Hoàn tác; hoàn tác lúc mất mạng thì được bấm thử lại.
void reportOutcome(BuildContext context, Outcome done) => showToast(context, done.message, onUndo: done.undo == null ? null : () => _undo(context, done));

Future<void> _undo(BuildContext context, Outcome done) async {
  if (!context.mounted) return;
  try {
    await done.undo!();
    if (context.mounted) showToast(context, done.undone!);
  } on ApiException catch (e) {
    if (context.mounted) showToast(context, e.message, onUndo: e.offline ? () => _undo(context, done) : null, undoLabel: 'Thử lại');
  }
}
