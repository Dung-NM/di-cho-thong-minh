import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Màn hình rộng như laptop thì hiện app trong một khung cỡ điện thoại ở giữa. Điện thoại thì để nguyên.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});

  final Widget child;

  static const _size = Size(412, 900);
  static const _gap = 16.0;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // Cạnh ngắn: điện thoại xoay ngang không phải màn hình rộng.
    final wide = media.size.width >= 600 && media.size.shortestSide >= 480;
    final size = wide ? Size(_size.width, min(_size.height, media.size.height - 2 * _gap)) : media.size;
    // Luôn cùng một cây widget, để kéo hẹp cửa sổ không làm mất màn đang mở.
    return ColoredBox(
      color: wide ? AppColors.desk : AppColors.ground,
      child: Center(
        child: Container(
          width: size.width,
          height: size.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(wide ? AppRadius.frame : 0),
            boxShadow: [if (wide) const BoxShadow(color: AppColors.deskShadow, blurRadius: 32, offset: Offset(0, 8))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(wide ? AppRadius.frame : 0),
            clipBehavior: wide ? Clip.antiAlias : Clip.none,
            child: MediaQuery(data: media.copyWith(size: size), child: child),
          ),
        ),
      ),
    );
  }
}

/// Trên laptop kéo được bằng chuột như vuốt tay, kể cả hàng nút nằm ngang.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {...super.dragDevices, PointerDeviceKind.mouse};
}
