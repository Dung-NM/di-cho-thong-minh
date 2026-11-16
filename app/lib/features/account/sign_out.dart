import 'package:flutter/widgets.dart';

import '../../data/session.dart';
import '../../ui/overlays.dart';

/// [waiting] là số món đã đánh dấu mà chưa gửi được; đăng xuất thì mất các món đó.
Future<void> askSignOut(BuildContext context, Session session, {int waiting = 0}) async {
  final yes = await confirmSheet(
    context,
    title: 'Đăng xuất?', message: waiting == 0 ? 'Bạn cần nhập lại mật khẩu cho lần sau.' : '$waiting món đã đánh dấu ở danh sách mua chưa gửi được vì mất mạng. Đăng xuất bây giờ thì mất các món này.',
    confirm: waiting == 0 ? 'Đăng xuất' : 'Vẫn đăng xuất',
    cancel: 'Ở lại',
    danger: waiting > 0,
  );
  if (yes) await session.logout();
}
