import 'package:flutter/widgets.dart';

import '../../data/session.dart';
import '../../ui/overlays.dart';

Future<void> askSignOut(BuildContext context, Session session) async {
  final yes = await confirmSheet(context, title: 'Đăng xuất?', message: 'Bạn cần nhập lại mật khẩu cho lần sau.', confirm: 'Đăng xuất', cancel: 'Ở lại');
  if (yes) await session.logout();
}
