import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.green).copyWith(
    primary: AppColors.green,
    onPrimary: AppColors.surface,
    secondaryContainer: AppColors.sunSoft,
    onSecondaryContainer: AppColors.onSun,
    surface: AppColors.surface,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.muted,
    outline: AppColors.controlBorder,
    outlineVariant: AppColors.divider,
    error: AppColors.danger,
    scrim: AppColors.scrim,
  );
  return ThemeData(
    platform: TargetPlatform.android, // bản web trên máy tính cũng giữ cỡ nút và cách chuyển màn của điện thoại
    colorScheme: scheme,
    fontFamily: AppText.family,
    scaffoldBackgroundColor: AppColors.ground,
    splashFactory: InkRipple.splashFactory,
    textTheme: TextTheme(bodyLarge: AppText.body, bodyMedium: AppText.body, bodySmall: AppText.small, titleLarge: AppText.pageTitle, labelLarge: AppText.button),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: AppColors.surface,
      headerForegroundColor: AppColors.ink,
      headerHeadlineStyle: AppText.tabTitle,
      headerHelpStyle: AppText.small,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sheet)),
    ),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: AppColors.green, selectionHandleColor: AppColors.green),
  );
}

/// Đầu trang nền trắng nên biểu tượng trên thanh trạng thái phải tối màu.
const kSystemBars = SystemUiOverlayStyle(
  statusBarColor: Color(0x00000000),
  statusBarIconBrightness: Brightness.dark,
  systemNavigationBarColor: AppColors.surface,
  systemNavigationBarIconBrightness: Brightness.dark,
);
