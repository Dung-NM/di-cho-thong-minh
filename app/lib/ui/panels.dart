import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Khung trắng viền mảnh; các con cách nhau bằng một đường kẻ.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.panel),
      side: const BorderSide(color: AppColors.panelBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, child) in children.indexed) ...[if (i > 0) const Divider(height: 1, thickness: 1, color: AppColors.divider), child],
      ],
    ),
  );
}

/// Một dòng trong [Panel]: hình, tên, ghi chú, phần bên phải.
class ListRow extends StatelessWidget {
  const ListRow({super.key, required this.title, this.subtitle, this.leading, this.detail, this.below, this.trailing, this.onTap, this.showChevron = false, this.selected = false});

  final String title;
  final String? subtitle;

  /// Thay cho [subtitle] khi ghi chú có nhiều màu.
  final Widget? detail;

  /// Phần nằm dưới cả dòng, ví dụ nút cộng trừ khi chữ to không đủ chỗ bên phải.
  final Widget? below;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;
  final bool selected;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? AppColors.selected : AppColors.surface,
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: _stack(
            Row(
              children: [
              if (leading != null) ...[leading!, const SizedBox(width: 12)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: AppText.rowTitle),
                    if (subtitle != null) ...[const SizedBox(height: 2), Text(subtitle!, style: AppText.small)],
                    if (detail != null) ...[const SizedBox(height: 2), detail!],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              if (showChevron) ...[const SizedBox(width: 8), const Icon(LucideIcons.chevronRight, size: 20, color: AppColors.chevron)],
            ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _stack(Widget row) => below == null ? row : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [row, const SizedBox(height: 8), below!]);
}

/// Như [Panel] nhưng chỉ dựng những dòng đang thấy, dùng cho danh sách có thể rất dài.
class SliverPanel extends StatelessWidget {
  const SliverPanel({super.key, required this.count, required this.itemBuilder});

  final int count;
  final IndexedWidgetBuilder itemBuilder;

  static const _corner = Radius.circular(AppRadius.panel);

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    sliver: DecoratedSliver(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(_corner),
        border: Border.all(color: AppColors.panelBorder),
      ),
      sliver: SliverList.builder(
        itemCount: count,
        itemBuilder: (context, i) => ClipRRect(
          borderRadius: BorderRadius.vertical(top: i == 0 ? _corner : Radius.zero, bottom: i == count - 1 ? _corner : Radius.zero),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [if (i > 0) const Divider(height: 1, thickness: 1, color: AppColors.divider), itemBuilder(context, i)],
          ),
        ),
      ),
    ),
  );
}

/// Nhãn nhỏ ở cuối dòng, ví dụ "Đang ẩn".
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(color: AppColors.neutral, borderRadius: BorderRadius.circular(8)),
    // Nhãn phụ chỉ phóng tới 1,3 lần để nhường chỗ cho tên.
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Text(text, style: AppText.nav.copyWith(fontWeight: FontWeight.w600, color: AppColors.onNeutral)),
    ),
  );
}

/// Ô nhắc nhở màu cam nhạt, có thể kèm một nút.
class NoteBox extends StatelessWidget {
  const NoteBox({super.key, required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    container: true,
    child: Container(
      padding: EdgeInsets.fromLTRB(12, 12, 12, action == null ? 12 : 4),
      decoration: BoxDecoration(color: AppColors.noteBackground, borderRadius: BorderRadius.circular(AppRadius.field)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 20, color: AppColors.onNote)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: AppText.label.copyWith(color: AppColors.onNote, fontWeight: FontWeight.w500)),
                if (action != null) Transform.translate(offset: const Offset(-8, 0), child: action),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
