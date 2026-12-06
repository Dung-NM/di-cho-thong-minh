import 'package:flutter/widgets.dart';

/// Màu của giao diện đã duyệt (kiểu Men gốm, màu Sạp chợ). Không viết mã màu ở nơi khác.
abstract final class AppColors {
  static const green = Color(0xFF0B6B3A);
  static const ground = Color(0xFFEFF7EC);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF12291C);
  static const muted = Color(0xFF4C6355);

  static const sun = Color(0xFFFFC93C);
  static const sunSoft = Color(0xFFFFE39A); // nút thêm, tab đang mở, hôm nay
  static const onSun = Color(0xFF3D2C00);
  static const selected = Color(0xFFFFF8E0); // dòng đang chọn
  static const patternDot = Color(0xFFF2B200);

  static const divider = Color(0xFFE2EDDF);
  static const panelBorder = Color(0xFFD3E4D0);
  static const controlBorder = Color(0xFFB3C9B6);
  static const track = Color(0xFFDCEBD8);
  static const chevron = Color(0xFF6B786F);

  static const neutral = Color(0xFFE6EBE7);
  static const onNeutral = Color(0xFF3F4B44);
  static const disabled = Color(0xFFDCE3DD);
  static const onDisabled = Color(0xFF4B5850);

  static const danger = Color(0xFF9E1C1C);
  static const warning = Color(0xFF8F4000);
  static const noteBackground = Color(0xFFFFF0DF);
  static const onNote = Color(0xFF7A3700);
  static const goodBackground = Color(0xFFDDEDE2);
  static const onGood = Color(0xFF0F4D2E);
  static const toastAction = Color(0xFFA9E0BE);

  /// Hai màu của biểu đồ đồ bỏ đi, đã thử cho người mù màu và đủ đậm trên nền trắng.
  static const chartExpired = warning;
  static const chartOther = Color(0xFFD07D1C);

  /// Nền chữ cái đầu tên của từng thành viên.
  static const avatars = [sunSoft, Color(0xFFDBE9F6), Color(0xFFFDE4CD), Color(0xFFEAE2F4)];

  /// Nền ô hình theo loại thực phẩm, tra bằng tên hình của loại. Loại mới thêm dùng [neutral].
  static const tints = {
    'carot': Color(0xFFE1F0DA),
    'thitbo': Color(0xFFFADFDC),
    'caloc': Color(0xFFDBE9F6),
    'trung': Color(0xFFFAEDBE),
    'tao': Color(0xFFFDE4CD),
    'gao': Color(0xFFECE4D9),
    'muoi': Color(0xFFEAE2F4),
  };

  static const scrim = Color(0x80101C14);

  /// Bản web trên màn hình rộng: nền quanh khung điện thoại và bóng của khung.
  static const desk = Color(0xFFCFE0CB);
  static const deskShadow = Color(0x33101C14);
}

abstract final class AppRadius {
  static const panel = 18.0;
  static const button = 14.0;
  static const field = 12.0;
  static const sheet = 20.0;
  static const frame = 28.0;
}

/// Vùng chạm nhỏ nhất của mọi nút.
const kMinTouch = 48.0;

/// Kiểu chữ. Plus Jakarta Sans có dấu cách hẹp nên nới thêm giữa các từ.
abstract final class AppText {
  static const family = 'PlusJakartaSans';

  static TextStyle _style(double size, double lineHeight, FontWeight weight) => TextStyle(
    fontFamily: family,
    fontSize: size,
    height: lineHeight / size,
    fontWeight: weight,
    letterSpacing: 0, // bỏ khoảng cách chữ mặc định của Material
    wordSpacing: size * 0.12,
    color: AppColors.ink,
  );

  static final appName = _style(32, 40, FontWeight.w700).copyWith(color: AppColors.green);
  static final tabTitle = _style(29, 36, FontWeight.w700).copyWith(color: AppColors.green);
  static final pageTitle = _style(20, 28, FontWeight.w700).copyWith(color: AppColors.green);
  static final sheetTitle = _style(21, 28, FontWeight.w700);
  static final section = _style(17, 24, FontWeight.w700);
  static final button = _style(16, 22, FontWeight.w600);
  static final body = _style(16, 24, FontWeight.w400);
  static final rowTitle = _style(16, 22, FontWeight.w500);
  static final label = _style(15, 21, FontWeight.w600);
  static final value = _style(16, 22, FontWeight.w600);
  static final small = _style(14, 20, FontWeight.w400).copyWith(color: AppColors.muted);
  static final nav = _style(13, 17, FontWeight.w500).copyWith(color: AppColors.muted);
}
