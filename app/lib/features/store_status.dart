import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../data/home_store.dart';
import '../ui/buttons.dart';
import '../ui/panels.dart';
import '../ui/states.dart';
import '../ui/tokens.dart';

/// Nội dung tab khi chưa có gì để hiện: đang tải, hoặc không tải được.
class NothingYet extends StatelessWidget {
  const NothingYet(this.store, {super.key, required this.what});

  final HomeStore store;

  /// Ví dụ "tủ lạnh".
  final String what;

  static Widget? retryButton(HomeStore store) => store.error == null ? null : PrimaryButton('Thử lại', icon: LucideIcons.refreshCw, onPressed: store.refreshQuietly);

  @override
  Widget build(BuildContext context) => store.error != null
      ? EmptyState(icon: LucideIcons.wifiOff, title: 'Chưa tải được $what', message: store.error!)
      : Center(child: Semantics(label: 'Đang tải', child: const CircularProgressIndicator(color: AppColors.green)));
}

/// Các ô nhắc đứng đầu nội dung: mất mạng, và những món đánh dấu mà máy chủ không nhận.
List<Widget> storeNotes(HomeStore store, {required String offline}) => [
  if (store.error != null) ...[NoteBox(icon: LucideIcons.wifiOff, text: offline), const SizedBox(height: 12)],
  if (store.notices.isNotEmpty) ...[
    NoteBox(icon: LucideIcons.circleAlert, text: store.notices.join('\n'), action: LinkButton('Đã hiểu', onPressed: store.clearNotices)),
    const SizedBox(height: 12),
  ],
];
