import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Hình món ăn đóng gói sẵn trong assets/art. [name] là cột `art` trên máy chủ.
class FoodArt extends StatelessWidget {
  const FoodArt(this.name, {super.key, this.size = 32});

  final String name;
  final double size;

  /// Tên các hình có trong app. Tên lạ (máy chủ mới hơn app) thì dùng hình chung.
  static const names = {
    'thitbo', 'bachi', 'suon', 'ga', 'tom', 'caloc', 'trung', 'sua', 'dauphu', //
    'raumuong', 'cachua', 'hanhtay', 'hanhla', 'khoaitay', 'carot', 'bido', 'caingot', 'toi', 'gung', 'nam',
    'chuoi', 'cam', 'tao', 'dua', 'gao', 'mi', 'pho', 'nuocmam', 'dauan', 'duong', 'muoi', 'me',
    'ot', 'otchuong', 'catim', 'ngo', 'khoailang', 'suplo', 'duachuot', 'dauque', 'rauthom', 'xoai', 'duahau', 'chanh', 'lac', 'cotdua',
    'canhga', 'xucxich', 'cua', 'ngheu', 'muc', 'phomai', 'bo',
    'r_canhchua', 'r_boxao', 'r_raumuong', 'r_suonram', 'r_trungchien', 'r_canhkhoai', 'r_gaham', 'r_new',
  };
  static const fallback = 'r_new';

  static String assetOf(String name) => 'assets/art/${names.contains(name) ? name : fallback}.svg';

  @override
  Widget build(BuildContext context) => SvgPicture.asset(assetOf(name), width: size, height: size, excludeFromSemantics: true);
}

/// Hình món trên ô màu nhạt theo loại thực phẩm.
class FoodTile extends StatelessWidget {
  const FoodTile(this.name, {super.key, required this.tint, this.size = 44});

  final String name;
  final Color tint;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(size * 0.32)),
    child: FoodArt(name, size: size * 0.72),
  );
}
