import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/catalog.dart';
import '../../ui/buttons.dart';
import '../../ui/form.dart';
import '../../ui/overlays.dart';
import '../../ui/tokens.dart';

/// Lưu, ẩn, xóa dùng chung cho ba biểu mẫu. Xong việc thì đóng biểu mẫu và trả về câu báo.
mixin CatalogForm<T extends StatefulWidget> on State<T>, FormSubmit<T> {
  CatalogAdmin get admin;

  Future<void> perform(Map<String, String?> check, Future<void> Function() run, String done) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await submit(check, () async {
      await run();
      if (mounted) Navigator.of(context).pop(done);
    });
  }

  Future<void> _remove(CatalogEntry e) async {
    final yes = await confirmSheet(
      context,
      title: 'Xóa ${e.name}?',
      message: 'Chưa có gì dùng mục này. Xóa rồi thì không lấy lại được.',
      confirm: 'Xóa hẳn',
      cancel: 'Giữ lại',
      danger: true,
    );
    if (yes && mounted) await perform({}, () => admin.remove(e), 'Đã xóa ${e.name}');
  }

  /// [what] là "thực phẩm", "loại" hoặc "đơn vị".
  List<Widget> actionsFor(CatalogEntry e, String what) => [
    const SizedBox(height: 8),
    SecondaryButton(
      e.hidden ? 'Hiện lại' : 'Ẩn $what này',
      onPressed: busy ? null : () => perform({}, () => admin.setHidden(e, !e.hidden), e.hidden ? 'Đã hiện lại ${e.name}' : 'Đã ẩn, món cũ vẫn giữ nguyên'),
    ),
    const SizedBox(height: 8),
    if (e.inUse)
      Text(e is Food ? 'Món đang được dùng trong danh sách, tủ hoặc công thức nên chỉ ẩn, không xóa.' : 'Đang được dùng nên chỉ ẩn, không xóa.', style: AppText.small)
    else
      SecondaryButton('Xóa $what này', icon: LucideIcons.trash2, color: AppColors.danger, onPressed: busy ? null : () => _remove(e)),
  ];
}
